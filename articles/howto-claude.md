# How to connect PRA to Claude

This guide shows you how to let Claude run PRA analyses for you, in
Claude Code or Claude Desktop.

## 1. Install the extra packages

In R:

``` r

install.packages(c("ellmer", "mcptools", "jsonlite"))
```

Check that the tools load. This should print a number, not an error:

``` r

length(PRA::pra_tools())
```

## 2. Connect

### Claude Code

Run this in a terminal, in your project’s folder:

``` sh
claude mcp add -s project pra -- Rscript -e "PRA::pra_mcp_server()"
```

`-s project` shares the connection with anyone who uses the folder. To
have it in all your own projects instead, use `-s user`.

Start Claude Code and enter `/mcp` to confirm that `pra` is connected.

### Claude Desktop

1.  Open Settings, then Developer, then **Edit Config**. This opens
    `claude_desktop_config.json`.

2.  Add `pra` to it. If the file already has an `mcpServers` section,
    add only the `"pra"` line inside it:

    ``` json
    {
      "mcpServers": {
        "pra": { "command": "Rscript", "args": ["-e", "PRA::pra_mcp_server()"] }
      }
    }
    ```

3.  Quit Claude Desktop completely and open it again.

## 3. Add the skills

The skills tell Claude which method suits which question. For Claude
Code, copy them to your personal skills folder from R:

``` r

skills <- list.dirs(system.file("skills", package = "PRA"), recursive = FALSE)
dir.create("~/.claude/skills", recursive = TRUE, showWarnings = FALSE)
file.copy(skills, "~/.claude/skills", recursive = TRUE)
```

Repeat this after you update PRA. It replaces the old copies.

## 4. Try it

Ask something with numbers in it:

> Use PRA to simulate three tasks in weeks: design 2, 3 or 5; permits 2,
> 4 or 12; and building 6, 8 or 12 (shortest, most likely, longest).
> What is the P80, and which task drives the uncertainty?

Claude should ask to use `mcs_tool` and `sensitivity_tool`. If it
answers without using a tool, tell it to use the PRA tools, so that the
numbers come from the package.

## If it does not connect

- **`Rscript` is not found.** The app may not see the same path as your
  terminal. Run `file.path(R.home("bin"), "Rscript")` in R and use the
  result in place of `Rscript`. On Windows, write each backslash in the
  JSON file as two.

- **There is no package called PRA, or a package is missing.** The
  server may be using a different copy of R. Use the full path, as
  above, from the R where you installed PRA.

- **It still fails.** Run the server yourself to see the error:

  ``` sh
  Rscript -e "PRA::pra_mcp_server()"
  ```

  If it waits without printing an error, the server works and the
  problem is in the configuration. Press Ctrl+C to stop it.

## See also

- [Your AI
  co-pilot](https://paulgovan.github.io/PRA/book/ch-agent.html), for
  what each tool does
- [`pra_mcp_server()`](https://paulgovan.github.io/PRA/reference/pra_mcp_server.md)
  and
  [`pra_tools()`](https://paulgovan.github.io/PRA/reference/pra_tools.md)
