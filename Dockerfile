FROM nginx:latest

# Instala as ferramentas ping e curl solicitadas no escopo
RUN apt-get update && \
    apt-get install -y iputils-ping curl && \
    rm -rf /var/lib/apt/lists/*

# Configura o Nginx para Load Balance de Camada 4 (TCP) na porta 8080 -> webserver:80
RUN printf '%s\n' \
    'events {}' \
    '' \
    'stream {' \
    '    upstream backend_wordpress {' \
    '        server webserver:80;' \
    '    }' \
    '' \
    '    server {' \
    '        listen 8080;' \
    '        proxy_pass backend_wordpress;' \
    '    }' \
    '}' \
    > /etc/nginx/nginx.conf

EXPOSE 8080
