// PreToolUse hook: ask before destructive Git commands, then let RTK rewrite the rest.
// shortcut: reads commands as plain text, so `bash -c "..."` and scripts get past it. The pre-push hook is the backstop.
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { pathToFileURL } from "node:url";

const RULES = [
  [/^push\b.*\s(--force\S*|--mirror|--delete|--prune|-[a-zA-Z]*[fd][a-zA-Z]*|\+\S+|:\S+)(?=\s|$)/, "rewrites or deletes remote history"],
  [/^reset\b.*\s--(hard|merge)\b/, "discards uncommitted work"],
  [/^clean\b.*\s(--force|-[a-zA-Z]*f[a-zA-Z]*)(?=\s|$)/, "deletes untracked files"],
  [/^branch\b.*\s(-[a-zA-Z]*D[a-zA-Z]*|--delete\b.*--force|--force\b.*--delete)(?=\s|$)/, "deletes an unmerged branch"],
  [/^(checkout|switch)\b.*\s(-f|--force|--discard-changes)(?=\s|$)/, "discards uncommitted work"],
  [/^checkout\b.*\s(--\s+\S|\.(?=\s|$))/, "discards uncommitted work"],
  [/^restore\b(?!.*\s(--staged|-S)(?=\s|$))/, "discards uncommitted work"],
  [/^stash\s+(drop|clear)\b/, "deletes stashed work"],
  [/^worktree\s+remove\b.*\s(-f|--force)(?=\s|$)/, "deletes a worktree with its changes"],
  [/^(filter-branch|filter-repo)\b|^update-ref\b.*\s-d\b|^reflog\s+(expire|delete)\b/, "rewrites history"],
  [/^(commit|push|merge)\b.*\s--no-verify\b|^commit\b.*\s-[a-mo-zA-Z]*n[a-zA-Z]*(?=\s|$)/, "skips the Git hooks"],
];

export function danger(command) {
  // Quoted text (commit messages) is blanked, so that mentioning a command does not trigger the guard.
  const text = command.replace(/\\\n/g, " ").replace(/"(?:\\.|[^"\\])*"|'[^']*'/g, (q) => (/\s/.test(q) ? "''" : q.slice(1, -1)));
  for (const part of text.split(/[;&|\n()]+/)) {
    const m = part.trim().match(/^(?:\w+=\S*\s+|(?:sudo|env|command|rtk|bypass|proxy)\s+)*git(?:\.exe)?\s+(?:-[Cc]\s+\S+\s+|--?[\w-]+(?:=\S+)?\s+)*(.*)$/s);
    if (!m) continue;
    const hit = RULES.find(([re]) => re.test(m[1].trim()));
    if (hit) return hit[1];
  }
  return null;
}

function main() {
  const raw = readFileSync(0, "utf8");
  const input = JSON.parse(raw.replace(/^\uFEFF/, ""));
  const reason = danger(input.tool_input?.command ?? "");
  if (reason) {
    process.stdout.write(JSON.stringify({
      hookSpecificOutput: {
        hookEventName: "PreToolUse",
        permissionDecision: "ask",
        permissionDecisionReason: `This Git command ${reason}. It needs the Product Owner's explicit approval.`,
      },
    }));
    return;
  }
  if (input.tool_name !== "Bash") return;
  // RTK missing or failing: run the command unchanged. The session-start check reports a missing RTK.
  const rtk = spawnSync("rtk", ["hook", "claude"], { input: raw, encoding: "utf8", timeout: 5000 });
  if (rtk.status === 0) process.stdout.write(rtk.stdout);
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? "").href) main();
