class Quartermaster < Formula
  desc "AI ops agent watching your GitHub, Slack, and local AI session fleet"
  homepage "https://github.com/lexwebb/quartermaster"
  url "https://github.com/lexwebb/quartermaster/archive/refs/tags/v3.0.0.tar.gz"
  sha256 "e571ae09d5f5c152ae8cbe2d112898d068fafbd6e8e5744b3a2b3ebaf9210f72"
  license "PolyForm-Noncommercial-1.0.0"

  depends_on "git"
  # Pin node@22 (LTS): better-sqlite3 + sqlite-vec ship prebuilt natives for it, so the
  # install uses prebuild-install instead of compiling from source (which fails against
  # Homebrew's bleeding-edge `node`). node@22 is keg-only, so we call its bin explicitly.
  depends_on "node@22"

  def install
    node22 = Formula["node@22"]
    npm = node22.opt_bin/"npm"

    # Bundle the JS with esbuild (needs devDeps), then keep only the runtime natives the
    # bundle marks external. The 141MB embedding brain is NOT installed — it's optional and
    # provided at runtime by `ollama` if the user wants memory.
    system npm, "ci", "--include=dev"
    system npm, "run", "build"

    keep = %w[better-sqlite3 sqlite-vec sqlite-vec-darwin-arm64 sqlite-vec-darwin-x64
              sqlite-vec-linux-x64 sqlite-vec-linux-arm64 bindings prebuild-install file-uri-to-path]
    lean = buildpath/"node_modules_lean"
    lean.mkpath
    keep.each do |m|
      src = buildpath/"node_modules"/m
      cp_r(src, lean/m) if src.exist?
    end
    rm_r buildpath/"node_modules"
    mv lean, buildpath/"node_modules"

    libexec.install "dist", "node_modules", "prompts", "bin", "package.json"
    # Launcher runs `node dist/*.js`; put node@22 first on PATH so it finds the matching
    # node the natives were prebuilt for, and point QM_CODE at libexec.
    (bin/"quartermaster").write_env_script libexec/"bin/quartermaster",
                                            QM_CODE: libexec,
                                            PATH:    "#{node22.opt_bin}:$PATH"
    bin.install_symlink "quartermaster" => "qm"
  end

  def caveats
    <<~EOS
      quartermaster needs a config file and a few external CLIs it shells out to:

        * Config: ~/.claude/quartermaster/config.json  (bot token, channels, repos)
          Copy config.example.json from the repo and fill it in.
        * `claude` CLI  — the reasoning engine (logged in). Install separately.
        * `gh` CLI      — for the review/digest passes (gh auth login).
        * `ollama`      — OPTIONAL, only for memory/RAG. `brew install ollama`
                          then `ollama pull bge-small-en-v1.5`. Without it, memory is off.

      Run `qm help` to get started. State lives in ~/.claude/quartermaster
      (override with $QM_DIR).
    EOS
  end

  test do
    assert_match "quartermaster", shell_output("#{bin}/qm help")
  end
end
