(() => {
  const BrowserMultiFormatReader = window.ZXing?.BrowserMultiFormatReader;
  if (!BrowserMultiFormatReader) return;

  // ZXing sets a muted attribute, but mobile playback checks the property.
  // Its default playback helper also waits forever when play() rejects.
  BrowserMultiFormatReader.prototype.playVideoOnLoadAsync = async function (video) {
    video.muted = true;
    video.playsInline = true;
    let timeout;
    try {
      await Promise.race([
        video.play(),
        new Promise((_, reject) => {
          timeout = setTimeout(() => reject(new Error('Camera preview timed out')), 10000);
        }),
      ]);
    } finally {
      clearTimeout(timeout);
    }
  };
})();
