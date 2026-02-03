#!/usr/bin/env bash

cat > .env <<EOL
EBK_SECURITY_SECRET_KEY=$(openssl rand -base64 64 | tr -dc 'a-zA-Z0-9!@#$%^&*' | head -c 64)
EOL
