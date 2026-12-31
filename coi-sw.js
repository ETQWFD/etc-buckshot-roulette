// 为 GitHub Pages 注入跨域隔离响应头，启用 SharedArrayBuffer（Godot 4 Web 必需）
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

self.addEventListener('fetch', (event) => {
	const r = event.request;
	const url = new URL(r.url);
	const sameOrigin = url.origin === self.location.origin;
	const isNavigate = r.mode === 'navigate';
	const isScript = sameOrigin && url.pathname.endsWith('.js');
	if (!isNavigate && !isScript) return;
	event.respondWith((async () => {
		try {
			const response = await fetch(r);
			if (response.status === 0 || response.type === 'opaqueredirect') return response;
			const headers = new Headers(response.headers);
			// 页面文档与 Worker 脚本都必须带齐 COEP/COOP/CORP，否则会被 coep-frame-resource-needs-coep-header 拦截
			headers.set('Cross-Origin-Embedder-Policy', 'require-corp');
			headers.set('Cross-Origin-Opener-Policy', 'same-origin');
			headers.set('Cross-Origin-Resource-Policy', 'cross-origin');
			return new Response(response.body, {
				status: response.status,
				statusText: response.statusText,
				headers: headers,
			});
		} catch (e) {
			return fetch(r);
		}
	})());
});
