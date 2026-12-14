FROM nginx:latest

RUN apt-get update && \
    apt-get install -y iputils-ping curl && \
    rm -rf /var/lib/apt/lists/*
    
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
