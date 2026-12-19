<!DOCTYPE html>
<html lang="${(locale.currentLanguageTag)!'it'}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Verifica Email - CiùIsMeglCheUan</title>
    <#if properties.styles?has_content>
        <#list properties.styles?split(' ') as style>
            <link href="${url.resourcesPath}/${style}" rel="stylesheet" />
        </#list>
    </#if>
</head>
<body>
<div class="top-bar">
    <div class="auth-buttons">
        <a href="${url.loginUrl}" class="btn btn-login">${msg("doLogIn")}</a>
        <a href="${(client.baseUrl)!'/'}" class="btn btn-register">Home</a>
    </div>
</div>

<div class="container">
    <div class="homepage-logo">
        <img src="${url.resourcesPath}/img/logo.png" alt="Logo">
    </div>

    <div class="register-card" style="text-align: center;">
        <h2 class="register-title">Controlla la tua email</h2>

        <#if message?has_content && (message.type != 'warning' || !isAppInitiatedAction??)>
            <div class="${(message.type == 'success')?then('alert-success', 'alert-error')}" style="display:block; margin-bottom: 16px;">
                <span>${kcSanitize(message.summary)?no_esc}</span>
            </div>
        </#if>

        <p style="font-size: 15px; line-height: 1.6; color: #374151; margin-bottom: 12px;">
            Ti abbiamo inviato un link di conferma all'indirizzo:<br>
            <strong>${(user.email)!''}</strong>
        </p>

        <p style="font-size: 14px; line-height: 1.5; color: #6b7280; margin-bottom: 24px;">
            Apri la tua casella di posta (controlla anche nello <em>Spam</em>) e clicca sul link per attivare il tuo account.
        </p>

        <a href="${url.loginAction}" class="btn-submit-register" style="display: inline-block; text-decoration: none; text-align: center;">
            Non hai ricevuto l'email? Inviala di nuovo
        </a>
    </div>

    <div class="powered-by">
        <p class="credits">Provided by CiùIsMeglCheUan</p>
    </div>
</div>
</body>
</html>