<!DOCTYPE html>
<html lang="${(locale.currentLanguageTag)!'it'}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>${msg("emailVerificationSubject")}</title>
</head>
<body style="margin:0; padding:0; background-color:#eef6fb; font-family:'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; color:#1f2937;">
<#assign displayName = (user.firstName?has_content)?then(user.firstName, (user.username!'utente'))>
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#eef6fb; padding:32px 16px;">
    <tr>
        <td align="center">
            <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width:580px; background-color:#ffffff; border-radius:18px; overflow:hidden; box-shadow:0 10px 30px rgba(0, 122, 184, 0.14);">
                <!-- Intestazione brand (niente <img src="localhost"> perché Gmail non può scaricarlo) -->
                <tr>
                    <td align="center" style="background:linear-gradient(135deg, #0099d5 0%, #007ab8 100%); background-color:#0088c6; padding:28px 24px;">
                        <div style="font-size:24px; font-weight:700; color:#ffffff;">TouristScooters</div>
                        <div style="font-size:12px; color:#d8f1fc; margin-top:4px; letter-spacing:1.2px; text-transform:uppercase;">Ci&ugrave;IsMeglCheUan</div>
                    </td>
                </tr>

                <!-- Corpo email -->
                <tr>
                    <td style="padding:32px 30px 24px 30px;">
                        <h1 style="margin:0 0 14px 0; font-size:22px; color:#007ab8;">${msg("emailVerificationHeading")}</h1>
                        <p style="margin:0 0 14px 0; font-size:15px; line-height:1.6;">${msg("emailVerificationIntro", displayName)}</p>
                        <p style="margin:0 0 24px 0; font-size:15px; line-height:1.6;">${msg("emailVerificationBody")}</p>

                        <!-- Pulsante CTA -->
                        <table role="presentation" cellspacing="0" cellpadding="0" border="0" align="center" style="margin:0 auto 24px auto;">
                            <tr>
                                <td align="center" style="border-radius:28px; background-color:#0099d5;">
                                    <a href="${link}" target="_blank" style="display:inline-block; padding:14px 34px; font-size:15px; font-weight:700; color:#ffffff; text-decoration:none; border-radius:28px;">
                                        ${msg("emailVerificationButton")}
                                    </a>
                                </td>
                            </tr>
                        </table>

                        <!-- Avviso scadenza -->
                        <div style="background-color:#f0f9ff; border-left:4px solid #0099d5; border-radius:8px; padding:12px 16px; margin-bottom:20px; font-size:13px; color:#0c4a6e;">
                            ${msg("emailVerificationExpiry", linkExpirationFormatter(linkExpiration))}
                        </div>

                        <!-- Link testuale di fallback -->
                        <p style="margin:0 0 6px 0; font-size:13px; color:#6b7280;">${msg("emailVerificationFallback")}</p>
                        <p style="margin:0 0 20px 0; font-size:12px; word-break:break-all;">
                            <a href="${link}" style="color:#007ab8;">${link}</a>
                        </p>

                        <hr style="border:none; border-top:1px solid #e5e7eb; margin:20px 0;">
                        <p style="margin:0; font-size:12px; color:#6b7280;">${msg("emailVerificationIgnore")}</p>
                    </td>
                </tr>

                <!-- Footer -->
                <tr>
                    <td align="center" style="background-color:#f9fafb; padding:16px 24px; border-top:1px solid #e5e7eb;">
                        <p style="margin:0; font-size:12px; color:#9ca3af;">${msg("emailFooter")}</p>
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>