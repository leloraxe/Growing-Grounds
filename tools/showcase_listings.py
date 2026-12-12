#!/usr/bin/env python3
"""Generate local listing drafts in four formats; never uploads or publishes."""
import argparse
import html
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "publishing/refresh"


def build(asset_base=None, sync_readme=False):
    data = json.loads((DEST / "content.json").read_text())
    base = (asset_base or "../../assets/showcase").rstrip("/")     # files name their folder: banner/..., refresh/...
    md, web, bb, plain, readme = [], [], [], [], []

    def paragraph(value):
        readme.append(value)
        md.append(value)
        web.append(f"<p>{html.escape(value)}</p>")
        bb.append(value)
        plain.append(value)

    def heading(value):
        readme.append("## " + value)
        md.append("## " + value)
        web.append(f"<h2>{html.escape(value)}</h2>")
        bb.append("[b]" + value + "[/b]")
        plain.append(value)

    def picture(filename, alt, gif=None):
        url = base + "/" + filename
        # PK, 2026-12-11: one animation instead of the picture cards. Nexus shows a GIF as a still black
        # frame, so its BBCode, the HTML and the README take the WebP; CurseForge's Markdown takes the GIF.
        readme.append(f"![{alt}](assets/showcase/{filename})")
        md.append(f"![{alt}]({base}/{gif or filename})")
        web.append(f'<p><img src="{html.escape(url,quote=True)}" alt="{html.escape(alt,quote=True)}" /></p>')
        bb.append(f"[img]{url}[/img]")
        plain.append(f"[Image: {filename} — {alt}]")

    def lead(bold, value, big=False):
        # Reprisal's form (PK, 2026-12-11): a bold lead and one or two plain sentences, no wall of headings.
        if big:
            # PK, 2026-12-12: the range line, bigger, above the base upgrade clip it introduces.
            # CurseForge draws h3 at body size (16 px) and h2 at 22 px: its copy takes h2, GitHub's h3.
            readme.append(f"### {bold} {value}")
            md.append(f"## **{bold}** {value}")
            web.append(f"<h2><strong>{html.escape(bold)}</strong> {html.escape(value)}</h2>")
            bb.append(f"[size=4][b]{bold}[/b] {value}[/size]")
            plain.append(f"{bold} {value}")
            return
        readme.append(f"**{bold}** {value}")
        md.append(f"**{bold}** {value}")
        web.append(f"<p><strong>{html.escape(bold)}</strong> {html.escape(value)}</p>")
        bb.append(f"[b]{bold}[/b] {value}")
        plain.append(f"{bold} {value}")

    if data.get("state"):
        paragraph(data["state"])
        web[-1] = web[-1].replace("<p>", '<p class="state">', 1)
    banner = data.get("banner")
    if banner:
        picture(banner["webp"], banner["alt"], banner.get("gif"))
    paragraph(data["intro"])
    for section in data["sections"]:
        if section.get("image"):
            picture(section["image"], section["alt"], section.get("gif"))
        elif section.get("lead"):
            lead(section["lead"], section["text"], section.get("big", False))
        else:
            heading(section["title"])
            paragraph(section["text"])
    readme_intro="# Growing Grounds\n\n"+"\n\n".join(readme)+"\n\n"
    (DEST/"readme-intro.md").write_text(readme_intro)
    if sync_readme:
        path=ROOT/"README.md"
        existing=path.read_text()
        marker="## Install or update\n"
        if existing.count(marker)!=1:
            raise SystemExit("README structure changed; review the introduction boundary first.")
        path.write_text(readme_intro+
                        marker+existing.split(marker,1)[1])
    heading("Getting started")
    paragraph(data["install"])
    links = data["links"]
    md.append(" · ".join(f'[{item["label"]}]({item["url"]})' for item in links))
    web.append("<p>" + " · ".join(f'<a href="{html.escape(item["url"],quote=True)}">{html.escape(item["label"])}</a>' for item in links) + "</p>")
    bb.append(" · ".join(f'[url={item["url"]}]{item["label"]}[/url]' for item in links))
    plain.append("\n".join(f'{item["label"]}: {item["url"]}' for item in links))
    heading("Share your experience")
    before, after = data["feedback"].split("report a bug", 1)
    url=data["issues"]
    github=data.get("github_issues")
    # "GitHub" in the feedback line links the project's issues, beside the site's own comments.
    gh_md=after.replace("GitHub",f"[GitHub]({github})",1) if github else after
    gh_web=html.escape(after).replace("GitHub",f'<a href="{github}">GitHub</a>',1) if github else html.escape(after)
    gh_bb=after.replace("GitHub",f"[url={github}]GitHub[/url]",1) if github else after
    # The Markdown description is CurseForge's: its readers comment on that page.
    md.append(before+f'[report a bug]({data.get("issues_curseforge",url)})'+gh_md)
    web.append("<p>"+html.escape(before)+f'<a href="{url}">report a bug</a>'+gh_web+"</p>")
    bb.append(before+f"[url={url}]report a bug[/url]"+gh_bb)
    plain.append(data["feedback"]+"\n"+url+("\n"+github if github else ""))
    paragraph(data["credits"])
    for extension, blocks in [("md",md),("html",web),("bbcode",bb),("txt",plain)]:
        (DEST/f"description.{extension}").write_text("\n\n".join(blocks)+"\n")
    (DEST/"summary.txt").write_text(data["summary"]+"\n")
    # Readable local preview, no script, network assets or publication control.
    (DEST/"preview.html").write_text('''<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>Growing Grounds — local draft</title>
<style>body{margin:0;background:#141d27;color:#e8eef2;font:18px/1.65 sans-serif}main{max-width:896px;margin:0 auto;padding:32px 20px 64px}img{display:block;width:100%;height:auto}p{margin:20px 0 36px}h2{font-size:26px;margin-top:44px}a{color:#9af5de}p.state{padding:14px 18px;border-left:3px solid #1ee8c2;font-size:14px;color:#bfd5df}</style>
<main>'''+"\n".join(web)+"</main></html>\n")
    # The gallery: the banner's still first (the card), then the pictures of the description.
    gallery=([{"file":"banner/growing-grounds-banner.png","title":"Growing Grounds","caption":banner["alt"]}] if banner else [])
    gallery+=[{"file":s.get("gif") or s["image"],"title":s.get("title","Growing Grounds"),"caption":s["alt"]}
              for s in data["sections"] if s.get("image")]
    (DEST/"gallery.json").write_text(json.dumps({"state":data["state"],"images":gallery},indent=2)+"\n")
    word_count=sum(len(data.get(k,"").split()) for k in ["intro","install","feedback","credits"])
    word_count+=sum(len((s.get("lead","")+" "+s.get("text","")).split()) for s in data["sections"])
    print(json.dumps({"copy_words":word_count,"images":len(gallery),"state":"local draft"}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset-base",help="Optional already-published image base URL; default uses local relative files.")
    parser.add_argument("--sync-readme",action="store_true",help="Update the README introduction, preserving install and technical sections.")
    args=parser.parse_args()
    build(args.asset_base,args.sync_readme)
