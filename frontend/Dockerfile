FROM node:22-alpine AS build
WORKDIR /app
COPY package.json ./
RUN npm install
COPY . .
ARG VERSION=1.0.0
RUN npm run build && sed -i "s|</body>|<small style='position:fixed;bottom:6px;right:12px;background:white;color:#234;padding:4px'>TaskFlow v${VERSION}</small></body>|" dist/index.html

FROM nginx:1.28-alpine
COPY --from=build /app/dist /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 80
