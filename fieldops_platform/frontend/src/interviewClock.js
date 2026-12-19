export function activeDurationSeconds(accumulatedMilliseconds, activeSince, now, visible = true) {
  const saved = Number.isFinite(accumulatedMilliseconds)
    ? Math.max(0, accumulatedMilliseconds)
    : 0;
  const running = visible && Number.isFinite(activeSince)
    ? Math.max(0, now - activeSince)
    : 0;
  return Math.floor((saved + running) / 1000);
}
