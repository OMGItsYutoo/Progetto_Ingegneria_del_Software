<!DOCTYPE html>
<html lang="${(locale.currentLanguageTag)!'it'}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>${msg("loginTitle",(realm.displayName!''))}</title>
    <#if properties.styles?has_content>
        <#list properties.styles?split(' ') as style>
            <link href="${url.resourcesPath}/${style}" rel="stylesheet" />
        </#list>
    </#if>
</head>
<body>
<div class="top-bar">
    <div class="auth-buttons">
        <a href="${(client.baseUrl)!'/'}" class="btn btn-login">Home</a>
    </div>
</div>

<div class="container">
    <div class="homepage-logo">
        <img src="${url.resourcesPath}/img/logo.png" alt="Logo">
    </div>

    <div class="register-card" style="text-align:center;">
        <h2 class="register-title">
            <#if messageHeader??>${kcSanitize(msg("${messageHeader}"))?no_esc}<#else>${kcSanitize(message.summary)?no_esc}</#if>
        </h2>

        <p style="color:#374151; font-size:15px; line-height:1.6; margin-bottom:24px;">
            ${kcSanitize(message.summary)?no_esc}
        </p>

        <#if skipLink??>
        <#else>
            <#if pageRedirectUri?has_content>
                <a href="${pageRedirectUri}" class="btn-submit-register" style="display:inline-block; text-decoration:none;">
                    ${msg("backToApplication")}
                </a>
            <#elseif actionUri?has_content>
                <a href="${actionUri}" class="btn-submit-register" style="display:inline-block; text-decoration:none;">
                    ${msg("proceedWithAction")}
                </a>
            <#elseif (client.baseUrl)?has_content>
                <a href="${client.baseUrl}" class="btn-submit-register" style="display:inline-block; text-decoration:none;">
                    ${msg("backToApplication")}
                </a>
            <#else>
                <a href="/" class="btn-submit-register" style="display:inline-block; text-decoration:none;">
                    Torna alla Home
                </a>
            </#if>
        </#if>
    </div>

    <div class="powered-by">
        <p class="credits">Provided by CiùIsMeglCheUan</p>
    </div>
</div>
</body>
</html>