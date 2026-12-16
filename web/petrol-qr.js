// Flutter mounts the preview container before the tap. Each attempt owns its
// video because qr-scanner may still clean up the previous video after a retry.
window.PetrolQrSession = class {
  constructor(container, onStatus, onCode) {
    this.container = container;
    this.onStatus = onStatus;
    this.onCode = onCode;
    this.closed = false;
    this.onVisibilityChange = () => {
      if (document.hidden) this.finish('idle');
    };
  }

  async start() {
    if (!window.QrScanner) return this.finish('reader');
    if (!window.isSecureContext) return this.finish('insecure');
    if (!navigator.mediaDevices?.getUserMedia) return this.finish('unsupported');
    const policy = document.permissionsPolicy ?? document.featurePolicy;
    if (policy?.allowsFeature?.('camera') === false) return this.finish('policy');

    if (!this.container.isConnected || document.hidden) return this.finish('unavailable');
    document.addEventListener('visibilitychange', this.onVisibilityChange);
    this.timeout = setTimeout(() => this.finish('requestTimeout'), 30000);
    try {
      // Request the stream directly so permission and device errors stay distinct.
      const stream = await navigator.mediaDevices.getUserMedia({
        audio: false,
        video: {facingMode: {ideal: 'environment'}},
      });
      if (this.closed) {
        stream.getTracks().forEach(track => track.stop());
        return;
      }
      this.stream = stream;
      clearTimeout(this.timeout);
      this.timeout = setTimeout(() => this.finish('previewTimeout'), 8000);
      const track = stream.getVideoTracks()[0];
      if (!track || track.readyState === 'ended') return this.finish('ended');
      track.onended = () => this.finish('ended');
      const video = document.createElement('video');
      this.video = video;
      video.style.cssText = 'width:100%;height:100%;object-fit:cover;pointer-events:none';
      video.muted = true;
      video.playsInline = true;
      this.container.append(video);
      video.srcObject = stream;
      this.reader = new QrScanner(video, ({data}) => {
        if (this.closed || !data.trim()) return;
        this.stop();
        this.onCode(data.trim());
      }, {
        returnDetailedScanResult: true,
        maxScansPerSecond: 12,
        onDecodeError: error => {
          // The native BarcodeDetector path prefixes empty-frame errors
          // with "Scanner error: ", while the bundled worker returns them raw.
          if (String(error).endsWith(QrScanner.NO_QR_CODE_FOUND)) return;
          this.finish('reader');
        },
      });
      await this.reader.start();
      clearTimeout(this.timeout);
      if (!this.closed) this.onStatus('running');
    } catch (error) {
      this.finish(this.stream ? 'preview' : error?.name || 'unavailable');
    }
  }

  finish(status) {
    if (this.closed) return;
    this.stop();
    this.onStatus(status);
  }

  stop() {
    if (this.closed) return;
    this.closed = true;
    clearTimeout(this.timeout);
    document.removeEventListener('visibilitychange', this.onVisibilityChange);
    this.reader?.destroy();
    this.stream?.getTracks().forEach(track => track.stop());
    if (this.video) {
      this.video.srcObject = null;
      this.video.remove();
    }
  }

  static async scanImage(url) {
    try {
      const result = await QrScanner.scanImage(url, {returnDetailedScanResult: true});
      return result.data.trim();
    } finally {
      URL.revokeObjectURL(url);
    }
  }
};
