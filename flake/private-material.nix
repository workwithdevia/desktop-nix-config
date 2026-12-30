# True when a text looks like private key material. Never print the argument.
{lib}: text:
lib.any (marker: lib.hasInfix marker text) [
  "AGE-SECRET-KEY-1"
  "AGE-SECRET-KEY-PQ-1"
  "PRIVATE KEY-----"
]
