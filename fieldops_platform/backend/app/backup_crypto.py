import argparse
import base64
import os
import secrets
import tempfile
from pathlib import Path

from cryptography.exceptions import InvalidTag
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes


BACKUP_MAGIC = b"CMRGBA01"
_NONCE_LENGTH = 12
_TAG_LENGTH = 16
_CHUNK_SIZE = 1024 * 1024


def decode_backup_key(value: str) -> bytes:
    try:
        encoded = value.strip()
        key = base64.b64decode(encoded + "=" * (-len(encoded) % 4), altchars=b"-_", validate=True)
    except (ValueError, base64.binascii.Error) as exc:
        raise ValueError("BACKUP_ENCRYPTION_KEY must be a URL-safe base64-encoded 32-byte key") from exc
    if len(key) != 32:
        raise ValueError("BACKUP_ENCRYPTION_KEY must decode to exactly 32 bytes")
    if len(set(key)) < 16:
        raise ValueError("BACKUP_ENCRYPTION_KEY must contain at least 16 distinct byte values")
    return key


class EncryptedArchiveWriter:
    def __init__(self, output, key: bytes):
        self._output = output
        nonce = secrets.token_bytes(_NONCE_LENGTH)
        self._encryptor = Cipher(algorithms.AES(key), modes.GCM(nonce)).encryptor()
        self._encryptor.authenticate_additional_data(BACKUP_MAGIC)
        self._output.write(BACKUP_MAGIC + nonce)
        self._position = 0
        self._finished = False

    def write(self, data: bytes) -> int:
        if self._finished:
            raise ValueError("Cannot write to a finalized encrypted backup")
        encrypted = self._encryptor.update(data)
        self._output.write(encrypted)
        self._position += len(data)
        return len(data)

    def tell(self) -> int:
        return self._position

    def flush(self) -> None:
        self._output.flush()

    def finish(self) -> None:
        if self._finished:
            raise ValueError("Encrypted backup was already finalized")
        self._output.write(self._encryptor.finalize())
        self._output.write(self._encryptor.tag)
        self._output.flush()
        self._finished = True


def decrypt_backup(source_path: str, destination_path: str, key: bytes) -> None:
    destination = Path(destination_path)
    if destination.exists():
        raise FileExistsError(f"Refusing to overwrite existing file: {destination}")

    temporary_path = None
    try:
        with open(source_path, "rb") as source:
            source.seek(0, os.SEEK_END)
            encrypted_size = source.tell()
            if encrypted_size < len(BACKUP_MAGIC) + _NONCE_LENGTH + _TAG_LENGTH:
                raise ValueError("Encrypted backup is truncated")
            source.seek(0)
            header = source.read(len(BACKUP_MAGIC) + _NONCE_LENGTH)
            if header[:len(BACKUP_MAGIC)] != BACKUP_MAGIC:
                raise ValueError("Unrecognized encrypted backup format")
            nonce = header[len(BACKUP_MAGIC):]
            source.seek(encrypted_size - _TAG_LENGTH)
            tag = source.read(_TAG_LENGTH)
            ciphertext_size = encrypted_size - len(header) - _TAG_LENGTH
            source.seek(len(header))

            decryptor = Cipher(algorithms.AES(key), modes.GCM(nonce, tag)).decryptor()
            decryptor.authenticate_additional_data(BACKUP_MAGIC)
            destination.parent.mkdir(parents=True, exist_ok=True)
            with tempfile.NamedTemporaryFile(
                mode="wb", prefix=f".{destination.name}.", suffix=".partial",
                dir=destination.parent, delete=False,
            ) as temporary:
                temporary_path = temporary.name
                remaining = ciphertext_size
                while remaining:
                    chunk = source.read(min(_CHUNK_SIZE, remaining))
                    if not chunk:
                        raise ValueError("Encrypted backup is truncated")
                    remaining -= len(chunk)
                    temporary.write(decryptor.update(chunk))
                temporary.write(decryptor.finalize())
                temporary.flush()
                os.fsync(temporary.fileno())
        os.rename(temporary_path, destination)
    except InvalidTag as exc:
        raise ValueError("Backup authentication failed; key or file is invalid") from exc
    finally:
        if temporary_path and os.path.exists(temporary_path):
            os.remove(temporary_path)


def main() -> None:
    parser = argparse.ArgumentParser(description="Decrypt a CMRG encrypted backup archive")
    parser.add_argument("encrypted_backup")
    parser.add_argument("output_archive")
    args = parser.parse_args()
    key_text = os.environ.get("BACKUP_ENCRYPTION_KEY")
    if not key_text:
        parser.error("Set BACKUP_ENCRYPTION_KEY to the retained backup key before decryption")
    decrypt_backup(args.encrypted_backup, args.output_archive, decode_backup_key(key_text))


if __name__ == "__main__":
    main()
