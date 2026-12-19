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
        <#if realm.registrationAllowed && !registrationDisabled??>
            <a href="${url.registrationUrl}" class="btn btn-register">${msg("doRegister")}</a>
        </#if>
        <a href="${(client.baseUrl)!'/'}" class="btn btn-login">Home</a>
    </div>
</div>

<div class="container">
    <div class="homepage-logo">
        <img src="${url.resourcesPath}/img/logo.png" alt="Logo">
    </div>

    <div class="register-card">
        <h2 class="register-title">${msg("loginAccountTitle")}</h2>

        <#if message?has_content && (message.type != 'warning' || !isAppInitiatedAction??)>
            <div class="${(message.type == 'success')?then('alert-success', 'alert-error')}" style="display:block;">
                <span>${kcSanitize(message.summary)?no_esc}</span>
            </div>
        </#if>

        <#if realm.password>
            <form id="kc-form-login" action="${url.loginAction}" method="post" class="register-form">
                <div class="form-group">
                    <label for="username">
                        <#if !realm.loginWithEmailAllowed>${msg("username")}<#elseif !realm.registrationEmailAsUsername>${msg("usernameOrEmail")}<#else>${msg("email")}</#if>
                    </label>
                    <input tabindex="1" id="username" name="username" value="${(login.username!'')}" type="text" autofocus autocomplete="username" required />
                </div>

                <div class="form-group">
                    <label for="password">${msg("password")}</label>
                    <input tabindex="2" id="password" name="password" type="password" autocomplete="current-password" required />
                </div>

                <#if realm.resetPasswordAllowed>
                    <div class="form-group forgot-password-wrapper">
                        <a tabindex="3" href="${url.loginResetCredentialsUrl}" class="forgot-password-link">${msg("doForgotPassword")}</a>
                    </div>
                </#if>

                <input type="hidden" id="id-hidden-input" name="credentialId" <#if auth.selectedCredential?has_content>value="${auth.selectedCredential}"</#if>/>
                <button tabindex="4" class="btn-submit-register" name="login" id="kc-login" type="submit">${msg("doLogIn")}</button>
            </form>

            <#if social.providers??>
                <div id="kc-social-providers" style="margin-top: 20px;">
                    <div style="display: flex; align-items: center; text-align: center; color: #6b7280; font-size: 13px; margin-bottom: 14px;">
                        <span style="flex: 1; border-bottom: 1px solid #d1d5db;"></span>
                        <span style="padding: 0 10px;">oppure</span>
                        <span style="flex: 1; border-bottom: 1px solid #d1d5db;"></span>
                    </div>

                    <div class="kc-social-list">
                        <#list social.providers as p>
                            <a id="social-${p.alias}" href="${p.loginUrl}" class="kc-social-btn" title="Accedi con ${p.displayName!}">
                                <#if p.alias == "google">
                                    <svg width="20" height="20" viewBox="0 0 48 48" aria-hidden="true">
                                        <path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/>
                                        <path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/>
                                        <path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/>
                                        <path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/>
                                    </svg>
                                </#if>
                                <span>Continua con ${p.displayName!}</span>
                            </a>
                        </#list>
                    </div>
                </div>
            </#if>
        </#if>
    </div>

    <div class="powered-by">
        <p class="credits">Provided by CiùIsMeglCheUan</p>
    </div>
</div>
</body>
</html>