import math
import threading

import av
from huggingface_hub.errors import LocalEntryNotFoundError
import numpy as np

from .config import settings


MAX_AUDIO_SECONDS = 30 * 60
REVIEW_CONFIDENCE_THRESHOLD = 0.35


class ModelUnavailableError(RuntimeError):
    pass


class AudioDecodeError(ValueError):
    pass


class AudioDurationError(ValueError):
    pass


_model = None
_model_name = None
_model_lock = threading.Lock()
_transcription_lock = threading.Lock()


def _get_model():
    global _model, _model_name
    model_name = settings.whisper_model.strip().lower()
    if model_name not in {"tiny", "base"}:
        raise ModelUnavailableError("WHISPER_MODEL must be set to 'tiny' or 'base'.")

    with _model_lock:
        if _model is not None and _model_name == model_name:
            return _model, model_name

        from faster_whisper import WhisperModel

        try:
            model = WhisperModel(
                model_name,
                device="cpu",
                compute_type="int8",
                cpu_threads=settings.whisper_cpu_threads,
                download_root=settings.whisper_download_root or None,
                local_files_only=settings.whisper_local_files_only,
            )
        except (LocalEntryNotFoundError, OSError, RuntimeError, ValueError) as exc:
            if settings.whisper_local_files_only:
                raise ModelUnavailableError(
                    f"The local faster-whisper '{model_name}' model is not available or could not be loaded. "
                    "Download its weights on this server or explicitly allow a model download."
                ) from exc
            raise ModelUnavailableError(
                f"The faster-whisper '{model_name}' model could not be loaded."
            ) from exc
        _model, _model_name = model, model_name
        return _model, _model_name


def transcribe_audio_file(path: str) -> dict:
    model, model_name = _get_model()
    audio_samples = _decode_audio(path)
    text_parts = []
    weighted_confidence = 0.0
    weighted_no_speech = 0.0
    total_weight = 0.0
    with _transcription_lock:
        segments, info = model.transcribe(
            audio_samples,
            beam_size=3,
            vad_filter=True,
            condition_on_previous_text=False,
        )
        for segment in segments:
            segment_text = (segment.text or "").strip()
            if segment_text:
                text_parts.append(segment_text)
            duration = max(0.1, float(segment.end or 0) - float(segment.start or 0))
            no_speech = min(1.0, max(0.0, float(segment.no_speech_prob or 0)))
            log_probability = float(segment.avg_logprob or 0)
            confidence = min(1.0, max(0.0, math.exp(min(0.0, log_probability))))
            weighted_confidence += confidence * (1.0 - no_speech) * duration
            weighted_no_speech += no_speech * duration
            total_weight += duration

    transcript_text = " ".join(text_parts).strip()
    confidence_score = (
        weighted_confidence / total_weight
        if total_weight
        else 0.0
    )
    no_speech_probability = (
        weighted_no_speech / total_weight
        if total_weight
        else 1.0
    )
    quality_warning = ""
    quality_status = "ok"
    if not transcript_text:
        quality_status = "review"
        quality_warning = "No intelligible speech was detected; check for silence or unclear audio."
    elif (
        confidence_score < REVIEW_CONFIDENCE_THRESHOLD
        or no_speech_probability >= 0.65
    ):
        quality_status = "review"
        quality_warning = "Low-confidence or mostly non-speech audio; supervisor review is recommended."

    return {
        "transcript_text": transcript_text,
        "model_name": f"faster-whisper-{model_name}",
        "language": getattr(info, "language", None),
        "language_probability": _safe_probability(
            getattr(info, "language_probability", None),
        ),
        "confidence_score": round(confidence_score, 4),
        "no_speech_probability": round(no_speech_probability, 4),
        "quality_status": quality_status,
        "quality_warning": quality_warning,
    }


def _decode_audio(path: str) -> np.ndarray:
    samples = []
    decoded_sample_count = 0
    try:
        with av.open(path, mode="r") as container:
            audio_stream = next(
                (stream for stream in container.streams if stream.type == "audio"),
                None,
            )
            if audio_stream is None:
                raise AudioDecodeError("The uploaded file contains no audio track.")
            resampler = av.AudioResampler(format="fltp", layout="mono", rate=16000)
            for frame in container.decode(audio=audio_stream.index):
                for resampled in resampler.resample(frame):
                    frame_samples = resampled.to_ndarray().reshape(-1)
                    decoded_sample_count += frame_samples.size
                    if decoded_sample_count > MAX_AUDIO_SECONDS * 16000:
                        raise AudioDurationError(
                            "Audio longer than 30 minutes cannot be transcribed."
                        )
                    samples.append(frame_samples)
            for resampled in resampler.resample(None):
                frame_samples = resampled.to_ndarray().reshape(-1)
                decoded_sample_count += frame_samples.size
                if decoded_sample_count > MAX_AUDIO_SECONDS * 16000:
                    raise AudioDurationError(
                        "Audio longer than 30 minutes cannot be transcribed."
                    )
                samples.append(frame_samples)
    except AudioDurationError:
        raise
    except av.error.FFmpegError as exc:
        raise AudioDecodeError("The uploaded audio could not be decoded.") from exc
    if not samples:
        raise AudioDecodeError("The uploaded audio contains no decodable samples.")
    return np.concatenate(samples).astype(np.float32, copy=False)


def _safe_probability(value) -> float | None:
    if value is None:
        return None
    try:
        probability = float(value)
    except (TypeError, ValueError):
        return None
    return round(min(1.0, max(0.0, probability)), 4) if math.isfinite(probability) else None
