<!DOCTYPE html>
<html lang="${(locale.currentLanguageTag)!'it'}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Recupera password</title>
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
        <h2 class="register-title" style="margin-bottom: 6px;">Recupera password</h2>
        <p style="margin: 0 0 18px 0; font-size: 14px; color: #4b5563; text-align: center;">
            Inserisci la tua email e ti invieremo le istruzioni per reimpostare la password.
        </p>

        <#if message?has_content && (message.type != 'warning' || !isAppInitiatedAction??)>
            <div class="alert-error" style="display:block;">
                <span>${kcSanitize(message.summary)?no_esc}</span>
            </div>
        </#if>

        <form id="kc-reset-password-form" action="${url.loginAction}" method="post" class="register-form">
            <div class="form-group">
                <label for="username">Email</label>
                <input
                    type="email"
                    id="username"
                    name="username"
                    value="${(auth.attemptedUsername!'')}"
                    placeholder="nome@esempio.it"
                    autofocus
                    required
                />
            </div>

            <button type="submit" class="btn-submit-register">Invia link di recupero</button>

            <div style="margin-top: 14px; text-align: center;">
                <a href="${url.loginUrl}" style="font-size: 13.5px; color: #0284c7; text-decoration: none; font-weight: 500;">
                    ← Torna al login
                </a>
            </div>
        </form>
    </div>

    <div class="powered-by">
        <p class="credits">Provided by CiùIsMeglCheUan</p>
    </div>
</div>
</body>
</html>
