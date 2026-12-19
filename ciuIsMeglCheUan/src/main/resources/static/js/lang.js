document.addEventListener('DOMContentLoaded', function () {
  const selector = document.getElementById('language-selector');
  if (selector) {
    selector.addEventListener('change', function () {
      const url = new URL(window.location.href);
      url.searchParams.set('lang', this.value);
      window.location.href = url.toString();
    });
  }
});
