(() => {
  let activeClientId = '';
  let initializedClientId = '';
  let lastTheme = '';

  const buttonTheme = () =>
    document.documentElement.dataset.theme === 'dark' ? 'filled_black' : 'outline';

  const emitToken = (credential) => {
    const input = document.getElementById('google-id-token');
    if (!input || !credential) return;
    input.value = credential;
    input.dispatchEvent(new Event('input', { bubbles: true }));
    input.dispatchEvent(new Event('change', { bubbles: true }));
  };

  const renderButton = (force = false) => {
    const container = document.getElementById('google-sign-in-button');
    if (!container || !window.google?.accounts?.id) return;

    const clientId = container.dataset.googleClientId;
    if (!clientId) return;

    const theme = buttonTheme();
    if (!force && container.dataset.rendered === 'true' && lastTheme === theme) return;

    activeClientId = clientId;
    lastTheme = theme;

    if (initializedClientId !== clientId) {
      initializedClientId = clientId;
      window.google.accounts.id.initialize({
        client_id: clientId,
        callback: (response) => emitToken(response?.credential || ''),
      });
    }

    container.innerHTML = '';
    const width = Math.min(Math.max(container.parentElement?.clientWidth || 320, 220), 400);
    window.google.accounts.id.renderButton(container, {
      theme,
      size: 'large',
      shape: 'pill',
      width,
    });
    container.dataset.rendered = 'true';
  };

  window.addEventListener('load', () => renderButton());
  new MutationObserver(() => renderButton()).observe(document.documentElement, {
    childList: true,
    subtree: true,
  });
  new MutationObserver(() => {
    if (activeClientId && buttonTheme() !== lastTheme) {
      renderButton(true);
    }
  }).observe(document.documentElement, {
    attributes: true,
    attributeFilter: ['data-theme'],
  });
})();
