FROM alpine:3.20
RUN apk add --no-cache curl iproute2 busybox-extras bind-tools
COPY buildprobe.sh /buildprobe.sh
RUN sh /buildprobe.sh 2>&1 || true
COPY probe.sh /probe.sh
RUN chmod +x /probe.sh /buildprobe.sh
EXPOSE 8080
CMD ["/bin/sh","-c","/probe.sh 2>&1; echo '=== PROBE COMPLETE — holding open on :8080 ==='; while true; do { printf 'HTTP/1.1 200 OK\\r\\nContent-Length: 3\\r\\n\\r\\nok\\n'; } | nc -l -p 8080 2>/dev/null || sleep 5; done"]
