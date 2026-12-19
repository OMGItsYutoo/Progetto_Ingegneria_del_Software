document.addEventListener('DOMContentLoaded', function () {
    const forms = document.querySelectorAll('form.js-confirm-delete');
    forms.forEach(function (form) {
        form.addEventListener('submit', function (event) {
            const message = form.getAttribute('data-confirm')
                || 'Sei sicuro di voler eliminare questa prenotazione?';
            if (!window.confirm(message)) {
                event.preventDefault();
            }
        });
    });
});