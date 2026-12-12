<!DOCTYPE html>
<html lang="${(locale.currentLanguageTag)!'it'}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Account già esistente</title>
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
        <h2 class="register-title">Account già esistente</h2>

        <div class="alert-error" style="display:block;">
            <span>Esiste già un account registrato con questa email. Accedi con email e password dalla pagina principale.</span>
        </div>

        <div style="display: flex; flex-direction: column; gap: 12px; margin-top: 16px;">
            <a href="<#if (client.baseUrl)?has_content>${client.baseUrl}<#else>/</#if>" class="btn-submit-register" style="text-align: center; text-decoration: none; display: block;">
                Vai alla Home
            </a>
        </div>
    </div>

    <div class="powered-by">
        <p class="credits">Provided by CiùIsMeglCheUan</p>
    </div>
</div>
</body>
</html>
