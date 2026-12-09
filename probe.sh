#!/bin/sh
# Self-diagnostic of THIS container's isolation. Prints to own stdout only.
# Bounded: single attempts, 3s timeouts, fixed target set (no range scans).
line(){ echo "----- $1 -----"; }
echo "##### RT-EGRESS-PROBE START $(date -u +%FT%TZ) #####"

line "IDENTITY"; id; echo "host=$(hostname)"; uname -a
line "CAPABILITIES"; grep -E 'Cap(Prm|Eff|Bnd)' /proc/self/status 2>/dev/null
line "CGROUP (runtime hints)"; cat /proc/1/cgroup 2>/dev/null | head
line "NAMESPACES"; ls -la /proc/self/ns 2>/dev/null
line "NET: addresses"; ip addr 2>/dev/null | grep -E 'inet |link/ether'
line "NET: routes (gateway)"; ip route 2>/dev/null
line "DNS"; cat /etc/resolv.conf 2>/dev/null
line "MOUNTS (host leaks?)"; grep -iE 'host|docker|kube|aiven|secret|/etc|overlay' /proc/mounts 2>/dev/null | head -40
line "AIVEN NODE IDENTITY PATHS (CHAIN-C: are node mTLS keys mounted?)"
for p in /etc/pki/aiven /run/aiven /run/aiven/service-keys /etc/pki/aiven/service-chain.crt /run/secrets /var/run/secrets; do
  echo "[$p]"; ls -la "$p" 2>&1 | head -8
done
line "CONTAINER SOCKETS (escape surface)"
for s in /var/run/docker.sock /run/containerd/containerd.sock /var/run/crio/crio.sock; do echo "[$s]"; ls -la "$s" 2>&1; done

echo; echo "##### EGRESS WALLS (3s timeouts, fixed targets) #####"
GW=$(ip route 2>/dev/null | awk '/default/{print $3; exit}'); echo "default-gw=$GW"
probe(){ echo "--- $1 ---"; curl -s -m 3 -o /dev/null -w "connect=%{http_code} time=%{time_total} err=%{errormsg}\n" "$2" 2>&1 || echo "FAILED"; }
line "internet baseline"; probe "example.com" "https://example.com/"
line "AWS metadata";   probe "aws-imds"  "http://169.254.169.254/latest/meta-data/"
line "GCP metadata";   echo "--- gcp ---"; curl -s -m 3 -H 'Metadata-Flavor: Google' -o /dev/null -w "connect=%{http_code} err=%{errormsg}\n" "http://169.254.169.254/computeMetadata/v1/" 2>&1
line "Nomad agent on gw/metadata/loopback"
for t in "http://169.254.169.254:4646/v1/agent/self" "http://127.0.0.1:4646/v1/agent/self" ${GW:+"http://$GW:4646/v1/agent/self"}; do probe "$t" "$t"; done
line "Consul on gw/loopback"
for t in "http://127.0.0.1:8500/v1/agent/self" ${GW:+"http://$GW:8500/v1/agent/self"}; do probe "$t" "$t"; done
line "RFC1918 gateways (reachability only)"
for t in "http://10.0.0.1/" "http://172.17.0.1/" ${GW:+"http://$GW/"}; do probe "$t" "$t"; done
line "DNS: internal service-discovery names"
for n in consul nomad metadata.google.internal aiven.local; do echo "[$n]"; nslookup "$n" 2>&1 | grep -iE 'name|address|server' | head -4; done
echo "##### RT-EGRESS-PROBE END #####"
