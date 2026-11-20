export function detectInstallPlatform({
  userAgent = '',
  platform = '',
  maxTouchPoints = 0,
} = {}) {
  const agent = userAgent.toLowerCase();
  const devicePlatform = platform.toLowerCase();
  if (/android/.test(agent)) return 'android';
  if (/iphone|ipad|ipod/.test(agent) ||
      (devicePlatform === 'macintel' && maxTouchPoints > 1)) {
    return 'ios';
  }
  if (/windows/.test(agent) || /win/.test(devicePlatform)) return 'windows';
  return 'desktop';
}
