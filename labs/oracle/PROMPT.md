# The one prompt that built this lab

Paste it into Claude Code, Copilot agent mode or your own agent. Change the laptop line to match your machine.
The agent should end up with the same files you see in this folder.

This is the version I would give today. The first run used an older step 5 that told the agent to
generate the passwords into a local `.env` file; I dropped that, because an agent runs as you and can
read any file you can.

```text
Set up a local Oracle Database AI lab on this laptop and do every step on this machine yourself.

My laptop: Windows 11, Intel i5, 16 GB RAM, no GPU.
Memory budget: about 4-5 GB for Windows, 6 GB for WSL2 + Docker (Oracle), 3-4 GB for Ollama.
Because there is no GPU, use small 3-4B models that run on the CPU.

Steps:
1. Check that virtualization (Intel VT-x) is enabled.
2. Install WSL2 (wsl --install).
3. Limit WSL2 memory with a .wslconfig file in my user folder (memory=6GB, swap=2GB).
4. Install Docker Desktop with the WSL2 backend.
5. Start Oracle Database Free (AI Vector Search included) with docker compose in C:\lab\oracle.
   Publish port 1521 on localhost only. Create an application user "lab" for the lab work.
   Do not create, read, print or store any passwords yourself: ask me to set ORACLE_PASSWORD
   and APP_USER_PASSWORD as environment variables in my own terminal before the first start.
   Wait until the log shows "DATABASE IS READY TO USE!".
6. Install Ollama on Windows and pull qwen3:4b (text generation) and nomic-embed-text (embeddings).
   Keep only one model loaded at a time.
7. Install the Oracle SQL Developer extension in VS Code and create two connections to
   localhost:1521/FREEPDB1, one as system and one as lab.
8. Verify everything end to end: database login, a VECTOR_DISTANCE query, an embedding call
   to Ollama, and an embedding generated from SQL inside the database.

How to work:
- Use subagents for independent parts (for example script testing and verification) and run them in parallel.
- Install only from official sources (winget, vendor sites). Ask me before anything that needs a reboot,
  a licence acceptance or admin rights.
- Keep Oracle and Ollama on localhost; do not expose anything to the network.
- Make Docker Desktop, the Oracle container and Ollama start automatically when I sign in.
- Document every step with the exact commands in a Markdown manual (INSTALL-LOG.md),
  so I can repeat the whole setup by hand.
- At the end, show me a short summary table: each step, its result, and what still needs me.
```
