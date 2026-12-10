#! /usr/bin/env nix-shell
#! nix-shell -i python3 -p "python3.withPackages (ps: with ps; [ typer rich ])"
#
"""Check nix-security-box tools against Nixpkgs availability."""

import re
import glob
import subprocess
import json
import os
import tempfile
from dataclasses import dataclass
from pathlib import Path
from typing import Optional

import typer
from rich.console import Console
from rich.markup import escape
from rich.panel import Panel
from rich.progress import Progress, SpinnerColumn, TextColumn, TimeElapsedColumn
from rich.table import Table
from rich import box


console = Console()
app = typer.Typer(add_completion=False, rich_markup_mode="rich")


@dataclass
class Tool:
    name: str
    category: str
    commented: bool
    available: Optional[bool] = None
    version: Optional[str] = None


def starts_with_four_spaces(s: str) -> bool:
    """Check if a string starts with four or more spaces."""
    return re.search(r"^(?:\s{4})+(?!\s).*$", s) is not None


def collect_tools() -> list[Tool]:
    """Collect tools from all .nix files in the current directory."""
    tools: list[Tool] = []
    for nix_file in sorted(glob.glob("*.nix")):
        category = nix_file[:-4]
        with open(nix_file) as f:
            for line in f:
                if not starts_with_four_spaces(line):
                    continue
                stripped = line.strip()
                if stripped.startswith("#"):
                    # Commented-out tool: single-word, lowercase-start (filters section headers)
                    name = stripped.lstrip("#").strip()
                    if name and " " not in name and name[0].islower():
                        tools.append(Tool(name=name, category=category, commented=True))
                else:
                    tools.append(
                        Tool(name=stripped, category=category, commented=False)
                    )
    return tools


def build_nix_expr(tool_names: list[str]) -> str:
    """Build a Nix expression to check the availability of the given tools."""
    names_nix = "\n    ".join(f'"{n}"' for n in tool_names)
    return f"""\
let
  pkgs = import <nixpkgs> {{}};
  toolNames = [
    {names_nix}
  ];
  # Split "python3Packages.foo" into ["python3Packages" "foo"] for attrByPath
  checkTool = name:
    let
      parts  = pkgs.lib.splitString "." name;
      probed = builtins.tryEval (
        let pkg = pkgs.lib.attrByPath parts null pkgs;
        in if pkg == null then null
           else if builtins.isAttrs pkg then pkg.version or "present"
           else null
      );
    in if probed.success then probed.value else null;
in
  builtins.toJSON (
    builtins.listToAttrs (
      map (n: {{ name = n; value = checkTool n; }}) toolNames
    )
  )
"""


def _parse_nix_instantiate_output(raw: str) -> dict:
    """nix-instantiate --eval wraps strings in quotes with Nix escaping."""
    raw = raw.strip()
    if raw.startswith('"') and raw.endswith('"'):
        raw = raw[1:-1]
        raw = (
            raw.replace('\\"', '"')
            .replace("\\n", "\n")
            .replace("\\\\", "\\")
            .replace("\\t", "\t")
        )
    return json.loads(raw)


def run_nix_check(tool_names: list[str]) -> dict[str, Optional[str]]:
    """Run the Nix check for the given tool names and return their availability."""
    expr = build_nix_expr(tool_names)

    with tempfile.NamedTemporaryFile(
        mode="w", suffix=".nix", delete=False
    ) as temp_file:
        temp_file.write(expr)
        tmp = temp_file.name

    try:
        # Prefer `nix eval --raw`, output is a plain JSON string, no extra escaping
        result = subprocess.run(
            ["nix", "eval", "--raw", "--impure", "--file", tmp],
            capture_output=True,
            text=True,
            timeout=600,
        )
        if result.returncode == 0:
            return json.loads(result.stdout)

        # Fall back to nix-instantiate for older Nix setups
        result = subprocess.run(
            ["nix-instantiate", "--eval", "--strict", tmp],
            capture_output=True,
            text=True,
            timeout=600,
        )
        if result.returncode == 0:
            return _parse_nix_instantiate_output(result.stdout)

        console.print(f"[bold red]Nix evaluation failed:[/]\n{result.stderr[:2000]}")
        raise typer.Exit(1)
    finally:
        os.unlink(tmp)


def _make_table(
    headers: list[str],
    rows: list[list[str]],
    styles: list[str],
    con: Console,
) -> None:
    """Render a table with the given headers, rows and styles."""
    if not rows:
        con.print("  [dim](none)[/dim]\n")
        return

    t = Table(
        box=box.ROUNDED,
        show_lines=False,
        header_style="bold cyan",
        padding=(0, 1),
        expand=False,
    )
    for h in headers:
        t.add_column(h)
    for row in rows:
        t.add_row(
            *[f"[{s}]{escape(c)}[/]" if s else escape(c) for c, s in zip(row, styles)]
        )
    con.print(t)
    con.print(f"  [dim]({len(rows)} entries)[/dim]\n")


def report(checked: list[Tool], show_all: bool, con: Console) -> None:
    """Generate a report of tool availability in Nixpkgs."""
    active = [t for t in checked if not t.commented]
    commented = [t for t in checked if t.commented]

    active_ok = sorted(
        [t for t in active if t.available], key=lambda t: (t.category, t.name)
    )
    active_miss = sorted(
        [t for t in active if not t.available], key=lambda t: (t.category, t.name)
    )
    comm_ok = sorted(
        [t for t in commented if t.available], key=lambda t: (t.category, t.name)
    )
    comm_miss = sorted(
        [t for t in commented if not t.available], key=lambda t: (t.category, t.name)
    )

    summary = (
        f"Active tools    [bold]{len(active_ok)}/{len(active)}[/bold] present in nixpkgs  "
        f"[bold red]{len(active_miss)} missing[/bold red]\n"
        f"Commented out   [bold green]{len(comm_ok)} available again[/bold green]"
        f"  [dim]{len(comm_miss)} still unavailable[/dim]"
    )
    con.print(
        Panel(
            summary,
            title="[bold]NSTB - Nixpkgs Availability Report[/bold]",
            expand=False,
        )
    )

    con.print(
        f"\n[bold red]Active Tools NOT in Nixpkgs ({len(active_miss)})[/bold red]\n"
        "Referenced in .nix files but not found in Nixpkgs, often only available on unstable.\n"
    )
    _make_table(
        ["Tool", "Category"],
        [[t.name, t.category] for t in active_miss],
        ["red", "dim"],
        con,
    )

    con.print(
        f"\n[bold green]Commented Tools Now Available in Nixpkgs ({len(comm_ok)})[/bold green]\n"
    )
    _make_table(
        ["Tool", "Category", "Version"],
        [[t.name, t.category, t.version or ""] for t in comm_ok],
        ["green", "dim", ""],
        con,
    )

    if show_all:
        con.print(f"\n[bold]Active Tools in Nixpkgs ({len(active_ok)})[/bold]\n")
        _make_table(
            ["Tool", "Category", "Version"],
            [[t.name, t.category, t.version or ""] for t in active_ok],
            ["", "dim", "cyan"],
            con,
        )

        con.print(f"\n[bold]Commented Tools NOT in Nixpkgs ({len(comm_miss)})[/bold]\n")
        _make_table(
            ["Tool", "Category"],
            [[t.name, t.category] for t in comm_miss],
            ["dim", "dim"],
            con,
        )


@app.command()
def main(
    show_all: bool = typer.Option(
        False,
        "--all",
        "-a",
        help="Also show available tools and all commented-out entries.",
    ),
    output: Optional[Path] = typer.Option(
        None,
        "--output",
        "-o",
        help="Write a plain-text copy of the report to [cyan]FILE[/cyan].",
    ),
) -> None:
    """Check nix-security-box tools against Nixpkgs availability.

    Performs a single batch Nix evaluation so nixpkgs is loaded only once.
    Requires [bold]nix[/bold] 2.x or [bold]nix-instantiate[/bold] on PATH
    with nixpkgs in [cyan]NIX_PATH[/cyan].
    """
    tools = collect_tools()
    unique_names = list(dict.fromkeys(t.name for t in tools))

    n_cats = len(set(t.category for t in tools))
    n_active = sum(1 for t in tools if not t.commented)
    n_commented = sum(1 for t in tools if t.commented)

    console.print(
        f"Found [bold]{len(tools)}[/bold] entries "
        f"([cyan]{n_active}[/cyan] active, [dim]{n_commented}[/dim] commented) "
        f"across [bold]{n_cats}[/bold] categories - "
        f"[bold]{len(unique_names)}[/bold] unique package names.\n"
    )

    with Progress(
        SpinnerColumn(),
        TextColumn("[progress.description]{task.description}"),
        TimeElapsedColumn(),
        console=console,
        transient=True,
    ) as progress:
        progress.add_task(
            "Running batch Nix evaluation (nixpkgs loaded once)…", total=None
        )
        nixpkgs_results = run_nix_check(unique_names)

    for tool in tools:
        ver = nixpkgs_results.get(tool.name)
        tool.available = ver is not None
        tool.version = ver if ver and ver != "present" else ""

    report(tools, show_all, console)

    if output:
        with output.open("w") as f:
            file_con = Console(file=f, no_color=True, highlight=False)
            report(tools, show_all, file_con)
        console.print(f"[dim]Report also written to {output}[/dim]")


if __name__ == "__main__":
    app()
