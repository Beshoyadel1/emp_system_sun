{{flutter_js}}
{{flutter_build_config}}

// Allow affected browsers to bypass CanvasKit's WebGL shader compilation.
const softwareRendering =
  new URLSearchParams(window.location.search).get('renderer') === 'software';

_flutter.loader.load({
  config: softwareRendering
    ? { renderer: 'canvaskit', canvasKitForceCpuOnly: true }
    : {},
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}},
  },
});
