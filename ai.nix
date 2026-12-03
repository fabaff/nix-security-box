# Tools to work with LLM, RAG, skills, etc.

{ pkgs, lib, ... }:

{
  environment.systemPackages = with pkgs; [
    augustus-go
  ] ++ lib.optionals (builtins.hasAttr "agentic-radar" pkgs && (builtins.tryEval pkgs.agentic-radar).success) [
    agentic-radar
  ] ++ lib.optionals (builtins.hasAttr "julius-go" pkgs && (builtins.tryEval pkgs.julius-go).success) [
    julius-go
  ];
}
