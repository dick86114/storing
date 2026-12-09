FROM mcr.microsoft.com/playwright:v1.55.0-noble

WORKDIR /app

ENV NODE_ENV=production
ENV PORT=3000
ENV SINGLEFILE_COMMAND=single-file
ENV SINGLEFILE_BROWSER_EXECUTABLE_PATH=/usr/local/bin/playwright-chromium
ENV SINGLEFILE_TIMEOUT_MS=180000
ENV SINGLEFILE_MAX_BUFFER=83886080
ENV SINGLEFILE_MAX_CONCURRENCY=2
ENV SINGLEFILE_MAX_QUEUE=20

RUN apt-get update && \
    apt-get install -y --no-install-recommends tini && \
    rm -rf /var/lib/apt/lists/* && \
    ln -s "$(find /ms-playwright -name chrome -type f | head -n 1)" /usr/local/bin/playwright-chromium && \
    npm install -g single-file-cli@2.32.0 && \
    npm cache clean --force

COPY server.mjs ./server.mjs

EXPOSE 3000

ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["node", "server.mjs"]
