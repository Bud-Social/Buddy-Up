<!-- gstack:begin team-init hash:0344a0ed2a0ed6dfa0bd1a1570becdc3a7a34e2b -->
## gstack (REQUIRED — global install)
Before any work, check that gstack is installed (`~/.claude/skills/gstack`, or `skills/gstack` in the home folder of the tool you run in). If it is missing, stop, ask the user to run `git clone --depth 1 https://github.com/garrytan/gstack.git ~/.claude/skills/gstack && cd ~/.claude/skills/gstack && ./setup --team` and to restart. If `.claude/hooks/check-gstack.cjs` blocks a skill because Node.js or that file is missing, tell the user; never work around it.
<!-- gstack:end team-init -->
