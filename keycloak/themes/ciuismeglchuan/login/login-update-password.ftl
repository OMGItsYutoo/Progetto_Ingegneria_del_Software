<!DOCTYPE html>
<html lang="${(locale.currentLanguageTag)!'it'}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Imposta nuova password</title>
    <#if properties.styles?has_content>
        <#list properties.styles?split(' ') as style>
            <link href="${url.resourcesPath}/${style}" rel="stylesheet" />
        </#list>
    </#if>
</head>
<body>
<div class="top-bar">
    <div class="auth-buttons">
        <a href="<#if (client.baseUrl)?has_content>${client.baseUrl}<#else>/</#if>" class="btn btn-register">Home</a>
    </div>
</div>

<div class="container">
    <div class="homepage-logo">
        <img src="${url.resourcesPath}/img/logo.png" alt="Logo">
    </div>

    <div class="register-card">
        <h2 class="register-title" style="margin-bottom: 6px;">Nuova password</h2>
        <p style="margin: 0 0 18px 0; font-size: 14px; color: #4b5563; text-align: center;">
            Scegli una nuova password sicura per il tuo account.
        </p>

        <#if message?has_content && (message.type != 'warning' || !isAppInitiatedAction??)>
            <div class="alert-error" style="display:block;">
                <span>${kcSanitize(message.summary)?no_esc}</span>
            </div>
        </#if>

        <form id="kc-passwd-update-form" action="${url.loginAction}" method="post" class="register-form">
            <div class="form-group">
                <label for="password-new">Nuova password</label>
                <input
                    type="password"
                    id="password-new"
                    name="password-new"
                    autocomplete="new-password"
                    placeholder="Inserisci la nuova password"
                    autofocus
                    required
                />
            </div>

            <div class="form-group">
                <label for="password-confirm">Conferma nuova password</label>
                <input
                    type="password"
                    id="password-confirm"
                    name="password-confirm"
                    autocomplete="new-password"
                    placeholder="Ripeti la nuova password"
                    required
                />
            </div>

            <#if isAppInitiatedAction??>
                <div style="display: flex; gap: 10px; margin-top: 8px;">
                    <button type="submit" class="btn-submit-register" style="flex: 1;">Salva password</button>
                    <button type="submit" name="cancel-aia" value="true" class="btn btn-register" style="flex: 1; text-align: center;" formnovalidate>Annulla</button>
                </div>
            <#else>
                <button type="submit" class="btn-submit-register">Aggiorna password</button>
            </#if>
        </form>
    </div>

    <div class="powered-by">
        <p class="credits">Provided by CiùIsMeglCheUan</p>
    </div>
</div>
</body>
</html>
