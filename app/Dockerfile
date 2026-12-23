FROM registry.access.redhat.com/ubi9/nodejs-22

WORKDIR /opt/app-root/src

COPY --chown=1001:0 package.json package-lock.json ./
RUN npm ci --omit=dev

COPY --chown=1001:0 server.js ./

USER 1001
EXPOSE 3000
CMD ["node", "server.js"]
