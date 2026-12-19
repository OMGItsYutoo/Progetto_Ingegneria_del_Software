ui = true
disable_mlock = true

# HashiCorp Vault Production Hardening Guidelines - Control 36
deny_slash_in_templated_paths = true

# HashiCorp Vault Production Hardening Guidelines - Control 23
default_lease_ttl = "1h"
max_lease_ttl     = "24h"

storage "file" {
  path = "/vault/file"
}

listener "tcp" {
  address     = "0.0.0.0:8200"
  tls_disable = 1
}

api_addr = "http://vault:8200"