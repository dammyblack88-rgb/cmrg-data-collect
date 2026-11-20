export function captureGpsPosition(geolocation) {
  if (!geolocation?.getCurrentPosition) {
    return Promise.reject(new Error('This device does not support GPS capture'));
  }

  return new Promise((resolve, reject) => {
    geolocation.getCurrentPosition(
      position => {
        const { latitude, longitude, accuracy } = position.coords || {};
        if (
          !Number.isFinite(latitude)
          || !Number.isFinite(longitude)
          || latitude < -90
          || latitude > 90
          || longitude < -180
          || longitude > 180
          || !Number.isFinite(accuracy)
          || accuracy < 0
        ) {
          reject(new Error('The device returned invalid GPS coordinates'));
          return;
        }

        resolve({
          latitude,
          longitude,
          accuracy,
          captured_at: new Date(position.timestamp || Date.now()).toISOString(),
        });
      },
      reject,
      { enableHighAccuracy: true, maximumAge: 0, timeout: 15000 },
    );
  });
}
