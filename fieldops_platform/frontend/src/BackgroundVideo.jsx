import React, { useEffect, useRef, useState } from 'react';

export default function BackgroundVideo({
  videoId,
  poster,
  className = '',
  active = true,
  delayMs = 900,
}) {
  const containerRef = useRef(null);
  const videoRef = useRef(null);
  const [visible, setVisible] = useState(false);
  const [motionAllowed, setMotionAllowed] = useState(false);
  const [loaded, setLoaded] = useState(false);
  const [playing, setPlaying] = useState(false);
  const [available, setAvailable] = useState(null);

  useEffect(() => {
    if (!active || !motionAllowed) {
      setAvailable(false);
      return undefined;
    }
    let cancelled = false;
    fetch(`/api/promotional-videos/${encodeURIComponent(videoId)}`, { method: 'HEAD' })
      .then((response) => {
        if (!cancelled) setAvailable(response.ok && response.status !== 204);
      })
      .catch(() => {
        if (!cancelled) setAvailable(false);
      });
    return () => {
      cancelled = true;
    };
  }, [active, motionAllowed, videoId]);

  useEffect(() => {
    const connection = navigator.connection;
    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    setMotionAllowed(
      !reducedMotion
      && !connection?.saveData
      && !['slow-2g', '2g'].includes(connection?.effectiveType),
    );
  }, []);

  useEffect(() => {
    const element = containerRef.current;
    if (!element || !active || !motionAllowed) {
      return undefined;
    }
    if (!('IntersectionObserver' in window)) {
      setVisible(true);
      return undefined;
    }
    const observer = new IntersectionObserver(([entry]) => {
      setVisible(entry.isIntersecting);
    }, { rootMargin: '120px' });
    observer.observe(element);
    return () => observer.disconnect();
  }, [active, motionAllowed]);

  useEffect(() => {
    if (!active || !visible || !motionAllowed || loaded) return undefined;
    const timer = window.setTimeout(() => setLoaded(true), delayMs);
    return () => window.clearTimeout(timer);
  }, [active, delayMs, loaded, motionAllowed, visible]);

  useEffect(() => {
    const video = videoRef.current;
    if (!video) return;
    if (active && visible && loaded) {
      video.play().catch(() => setPlaying(false));
    } else {
      video.pause();
      setPlaying(false);
    }
  }, [active, loaded, visible]);

  const source = active && motionAllowed && loaded && available === true
    ? `/api/promotional-videos/${encodeURIComponent(videoId)}`
    : undefined;

  return (
    <div className={`background-video ${className}`} ref={containerRef} aria-hidden="true">
      {poster && (
        <img
          className="background-video__poster"
          src={poster}
          alt=""
          loading="lazy"
          decoding="async"
        />
      )}
      {source && (
        <video
          ref={videoRef}
          className={`background-video__video${playing ? ' is-playing' : ''}`}
          src={source}
          poster={poster}
          autoPlay
          loop
          muted
          playsInline
          preload="none"
          tabIndex={-1}
          onPlaying={() => setPlaying(true)}
          onPause={() => setPlaying(false)}
        />
      )}
    </div>
  );
}
