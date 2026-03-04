# Why Am I Being Asked to Log In?

This is normal. Here's what's happening and what to do.

---

## Why You See a Login Prompt

The hotseat terminal uses the company Claude account, not your personal one. The first time you open the hotseat terminal on your machine, Claude Code doesn't have a saved login for the company account yet — so it asks you to authenticate. This only happens once (or if your session expires, which is covered below).

---

## What the Login Flow Looks Like

1. You open the hotseat terminal (or type `hotseat` in a regular terminal).
2. Claude Code prints a message and opens a browser window automatically.
3. You log in with the company hotseat credentials in the browser.
4. The browser redirects back and shows a confirmation message.
5. The terminal continues — you're logged in.

**Critical: Do not close the browser before it redirects back.** The terminal is waiting for the browser to complete the handoff. If you close it early, the login fails and you'll need to start over by running `claude` again.

---

## How to Know It Worked

After a successful login, Claude Code will start normally in the terminal — you'll see the Claude prompt or a welcome message. The tab title will show "Claude (Hotseat)" confirming you're in the right account.

---

## If the Prompt Appears Again Weeks Later

Login sessions expire. If you see the login prompt again after a few weeks, that's normal — just go through the same steps above. Your settings and tools are not affected.

---

## Credentials

Contact Jon for the company hotseat account login credentials.
