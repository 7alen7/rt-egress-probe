# rt-egress-probe
Minimal self-diagnostic container: on start it prints its own namespace/capability/network
state and attempts a small fixed set of connectivity checks, then holds a port open. Used to
characterize container isolation in a hosting platform. Benign; no external data is sent.
