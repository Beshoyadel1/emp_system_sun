(() => {
  const Reader = window.ZXing?.BrowserMultiFormatReader;
  let attempt = null;

  function withDeadline(operation, milliseconds, onLateValue) {
    let expired = false;
    let timer;
    const result = Promise.resolve().then(operation).then((value) => {
      if (expired) onLateValue?.(value);
      return value;
    });
    const deadline = new Promise((_, reject) => {
      timer = setTimeout(() => {
        expired = true;
        reject(new DOMException('Camera startup timed out', 'TimeoutError'));
      }, milliseconds);
    });
    return Promise.race([result, deadline]).finally(() => clearTimeout(timer));
  }

  function stopTracks(stream) {
    stream.getTracks().forEach((track) => track.stop());
  }

  function stop(keepPreview = false) {
    if (!attempt) return;
    attempt.closed = true;
    attempt.restore?.();
    if (!keepPreview) attempt.releasePreview?.();
  }

  function mountPreview(video) {
    const view = video.parentElement;
    if (!view || view.isConnected) return;

    // MobileScanner exposes this platform view only after video.play() settles.
    // Keep it in the document until Flutter moves it into the scanner widget.
    const host = document.createElement('div');
    host.setAttribute('aria-hidden', 'true');
    host.style.cssText = 'position:fixed;top:0;left:0;width:1px;height:1px;' +
      'opacity:0;pointer-events:none;overflow:hidden';
    const observer = new MutationObserver(() => {
      if (view.parentElement !== host) release();
    });
    function release() {
      observer.disconnect();
      if (view.parentElement === host) view.remove();
      host.remove();
    }
    host.append(view);
    observer.observe(host, {childList: true});
    document.body.append(host);
    return release;
  }

  function watchTrack(track, current) {
    const apply = track.applyConstraints;
    if (typeof apply !== 'function') return;
    track.applyConstraints = async function (constraints) {
      track.applyConstraints = apply;
      current.stage = 'settings';
      try {
        await withDeadline(() => apply.call(track, constraints), 3000);
      } finally {
        current.stage = 'preview';
      }
    };
  }

  window.sunPetrolCamera = {
    begin() {
      stop();
      const current = attempt = {stage: 'library', error: '', closed: false};
      if (!Reader) {
        current.error = 'ZXingUnavailable';
        return false;
      }
      const devices = navigator.mediaDevices;
      const request = devices?.getUserMedia;
      current.stage = 'request';
      if (typeof request !== 'function') {
        current.error = 'MediaDevicesUnavailable';
        return false;
      }
      const policy = document.permissionsPolicy ?? document.featurePolicy;
      if (policy?.allowsFeature('camera') === false) {
        current.error = 'CameraBlockedBySitePolicy';
        return false;
      }

      async function requestScannerCamera(constraints) {
        current.restore();
        let permission;
        let requesting = true;
        const updatePermissionStage = () => {
          if (requesting && ['permission', 'request'].includes(current.stage)) {
            current.stage = permission.state === 'prompt' ? 'permission' : 'request';
          }
        };
        Promise.resolve().then(() => navigator.permissions?.query({name: 'camera'})).then((status) => {
          if (!requesting || !status) return;
          permission = status;
          updatePermissionStage();
          status.addEventListener('change', updatePermissionStage);
        }).catch(() => {
          // Some mobile browsers only expose the combined getUserMedia request.
        });
        try {
          const stream = await withDeadline(async () => {
            try {
              return await request.call(devices, constraints);
            } catch (error) {
              if (!['OverconstrainedError', 'NotFoundError'].includes(error?.name) ||
                  current.closed) {
                throw error;
              }
              current.stage = 'fallback';
              return request.call(devices, {
                audio: false,
                video: {facingMode: {ideal: 'environment'}},
              });
            }
          }, 12000, stopTracks);
          if (current.closed) {
            stopTracks(stream);
            throw new DOMException('Camera startup cancelled', 'AbortError');
          }
          current.stage = 'settings';
          stream.getVideoTracks().forEach((track) => watchTrack(track, current));
          return stream;
        } catch (error) {
          current.error = error?.name ?? 'CameraError';
          throw error;
        } finally {
          requesting = false;
          permission?.removeEventListener('change', updatePermissionStage);
        }
      }

      current.restore = () => {
        if (devices.getUserMedia === requestScannerCamera) {
          devices.getUserMedia = request;
        }
      };
      devices.getUserMedia = requestScannerCamera;
      return true;
    },
    stop,
    stage: () => attempt?.stage ?? 'library',
    error: () => attempt?.error ?? '',
  };

  if (!Reader) return;

  Reader.prototype.playVideoOnLoadAsync = async function (video) {
    const current = attempt;
    video.muted = true;
    video.playsInline = true;
    if (current) current.stage = 'preview';

    try {
      if (current && !current.closed) {
        current.releasePreview = mountPreview(video);
      }
      await withDeadline(() => video.play(), 7000);
      if (current) current.stage = 'scanner';
    } catch (error) {
      if (current) {
        current.releasePreview?.();
        current.error = error?.name ?? 'PlaybackError';
      }
      throw error;
    }
  };
})();
