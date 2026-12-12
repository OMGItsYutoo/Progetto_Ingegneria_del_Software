<!DOCTYPE html>
<html lang="${(locale.currentLanguageTag)!'it'}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>${msg("loginProfileTitle")}</title>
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
        <h2 class="register-title">${msg("loginProfileTitle")}</h2>

        <#if message?has_content && (message.type != 'warning' || !isAppInitiatedAction??)>
            <div class="${(message.type == 'success')?then('alert-success', 'alert-error')}" style="display:block;">
                <span>${kcSanitize(message.summary)?no_esc}</span>
            </div>
        </#if>

        <form id="kc-update-profile-form" action="${url.loginAction}" method="post" class="register-form">
            <#if user.editUsernameAllowed>
                <div class="form-group">
                    <label for="username">${msg("username")}</label>
                    <input type="text" id="username" name="username" value="${(user.username!'')}" autocomplete="username" required />
                </div>
            </#if>

            <div class="form-group">
                <label for="email">${msg("email")}</label>
                <input type="email" id="email" name="email" value="${(user.email!'')}" autocomplete="email" <#if !user.editEmailAllowed!true>readonly</#if> required />
            </div>

            <div class="form-group">
                <label for="firstName">${msg("firstName")}</label>
                <input type="text" id="firstName" name="firstName" value="${(user.firstName!'')}" autocomplete="given-name" required />
            </div>

            <div class="form-group">
                <label for="lastName">${msg("lastName")}</label>
                <input type="text" id="lastName" name="lastName" value="${(user.lastName!'')}" autocomplete="family-name" required />
            </div>

            <button type="submit" class="btn-submit-register">${msg("doSubmit")}</button>
        </form>
    </div>

    <div class="powered-by">
        <p class="credits">Provided by CiùIsMeglCheUan</p>
    </div>
</div>
</body>
</html>