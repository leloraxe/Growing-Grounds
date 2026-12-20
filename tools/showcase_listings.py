#!/usr/bin/env python3
"""Generate local listing drafts in four formats; never uploads or publishes."""
import argparse
import html
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "publishing/refresh"


def build(asset_base=None, sync_readme=False):
    data = json.loads((DEST / "content.json").read_text())
    base = (asset_base or "../../assets/showcase").rstrip("/")     # files name their folder: banner/..., refresh/...
    md, web, bb, plain, readme = [], [], [], [], []
    # Palished's form (PK, 2026-12-13: "i like how palished has all the feature lay out like that"): headings in the
    # mod's colour on Nexus, pictures centred. Without "accent" in content.json the page keeps the 0.2.5 form.
    accent = data.get("accent")

    def rich(value, kind):
        """**bold**, `code` and [text](url) in a text, written for each format (Nexus's BBCode and plain text keep a
        code word bare; plain text gives a link's address in brackets)."""
        out = []
        for i, part in enumerate(re.split(r"(\*\*.+?\*\*|`[^`]+`|\[[^\]]+\]\([^)\s]+\))", value)):
            if not i % 2:
                out.append(html.escape(part) if kind == "html" else part)
            elif part.startswith("**"):
                inner = rich(part[2:-2], kind)
                out.append({"md": f"**{inner}**", "html": f"<strong>{inner}</strong>", "bb": f"[b]{inner}[/b]"}.get(kind, inner))
            elif part.startswith("`"):
                word = part[1:-1]
                out.append({"md": part, "html": f"<code>{html.escape(word)}</code>"}.get(kind, word))
            else:
                text, url = re.match(r"\[([^\]]+)\]\(([^)]+)\)", part).groups()
                out.append({"md": part, "html": f'<a href="{html.escape(url, quote=True)}">{html.escape(text)}</a>',
                            "bb": f"[url={url}]{text}[/url]"}.get(kind, f"{text} ({url})"))
        return "".join(out)

    def paragraph(value):
        readme.append(rich(value, "md"))
        md.append(rich(value, "md"))
        web.append(f"<p>{rich(value, 'html')}</p>")
        bb.append(rich(value, "bb"))
        plain.append(rich(value, "txt"))

    def heading(value):
        readme.append("## " + value)
        md.append("## " + value)
        web.append(f"<h2>{html.escape(value)}</h2>")
        bb.append(f"[size=4][color={accent}][b]{value}[/b][/color][/size]" if accent else "[b]" + value + "[/b]")
        plain.append(value)

    def glance(block):
        """The list under the banner: one bold name and one short line per feature, then where to turn them off."""
        heading(block["title"])
        rows = [(item["name"], item["text"]) for item in block["items"]]
        readme.append("\n".join(f"- **{n}:** {rich(t, 'md')}" for n, t in rows))
        md.append(readme[-1])
        web.append("<ul>" + "".join(f"<li><strong>{html.escape(n)}:</strong> {rich(t, 'html')}</li>" for n, t in rows) + "</ul>")
        # Nexus: the closing line right under [/list], as on Palished's page.
        bb.append("[list]\n" + "\n".join(f"[*][b]{n}:[/b] {rich(t, 'bb')}" for n, t in rows) + "\n[/list]\n"
                  + rich(block["closing"], "bb"))
        plain.append("\n".join(f"- {n}: {rich(t, 'txt')}" for n, t in rows))
        for out, kind in ((readme, "md"), (md, "md"), (plain, "txt")):
            out.append(rich(block["closing"], kind))
        web.append(f"<p>{rich(block['closing'], 'html')}</p>")

    def picture(filename, alt, gif=None):
        url = base + "/" + filename
        # PK, 2026-12-11: one animation instead of the picture cards. Nexus shows a GIF as a still black
        # frame, so its BBCode, the HTML and the README take the WebP; CurseForge's Markdown takes the GIF.
        readme.append(f"![{alt}](assets/showcase/{filename})")
        md.append(f"![{alt}]({base}/{gif or filename})")
        web.append(f'<p><img src="{html.escape(url,quote=True)}" alt="{html.escape(alt,quote=True)}" /></p>')
        bb.append(f"[center][img]{url}[/img][/center]" if accent else f"[img]{url}[/img]")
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
    if data.get("intro_center"):
        # Palished's line under the banner: centred and larger on Nexus, bold elsewhere.
        intro = data["intro"]
        readme.append(f"**{intro}**")
        md.append(f"**{intro}**")
        web.append(f"<p><strong>{html.escape(intro)}</strong></p>")
        bb.append(f"[center][size=4]{intro}[/size][/center]")
        plain.append(intro)
    else:
        paragraph(data["intro"])
    how = data.get("how_to_install")
    if how:
        # PK, 2026-12-15: "put them upfront with clear instructions like your talking to a 6 years old", "make a UI
        # design with visual instruction": the install card, then the same steps in words, before the features.
        heading(how["title"])
        picture(how["image"], how["alt"])
        paragraph(how["intro"])
        steps = how["steps"]
        readme.append("\n".join(f"{n}. {rich(s, 'md')}" for n, s in enumerate(steps, 1)))
        md.append(readme[-1])
        web.append("<ol>" + "".join(f"<li>{rich(s, 'html')}</li>" for s in steps) + "</ol>")
        bb.append("[list=1]\n" + "\n".join(f"[*]{rich(s, 'bb')}" for s in steps) + "\n[/list]")
        plain.append("\n".join(f"{n}. {rich(s, 'txt')}" for n, s in enumerate(steps, 1)))
        for note in how["notes"]:
            paragraph(note)
    if data.get("glance"):
        glance(data["glance"])
    for section in data["sections"]:
        if section.get("image"):
            picture(section["image"], section["alt"], section.get("gif"))
        elif section.get("lead"):
            lead(section["lead"], section["text"], section.get("big", False))
        else:
            heading(section["title"])
            paragraph(section["text"])
            for item in section.get("media", []):
                picture(item["image"], item["alt"], item.get("gif"))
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
    remove = data.get("remove")
    if remove:
        # PK, 2026-12-15: every slot a mod adds has a way back to the game's own count, said on the page.
        heading(remove["title"])
        paragraph(remove["text"])
    more = data.get("more_from")
    if more:
        # PK, 2026-12-14: the other mods, linked on each site's own pages (VISIBILITE.md, fix 2).
        heading(more["title"])
        rows = more["items"]
        md.append("\n".join(f'- [{i["name"]} · {i["what"]}]({i["curseforge"]}): {i["text"]}' for i in rows))
        web.append("<ul>" + "".join(f'<li><a href="{html.escape(i["curseforge"],quote=True)}">{html.escape(i["name"]+" · "+i["what"])}</a>: {html.escape(i["text"])}</li>' for i in rows) + "</ul>")
        bb.append("[list]\n" + "\n".join(f'[*][url={i["nexus"]}]{i["name"]} - {i["what"]}[/url]: {i["text"]}[/*]' for i in rows) + "\n[/list]")
        plain.append("\n".join(f'- {i["name"]} - {i["what"]}: {i["nexus"]}' for i in rows))
    heading("Share your experience")
    before, after = data["feedback"].split("report a bug", 1)
    # The endorsement line is Nexus's only: CurseForge has no endorsements.
    endorse = (" " + data["endorse"]) if data.get("endorse") else ""
    url=data["issues"]
    github=data.get("github_issues")
    # "GitHub" in the feedback line links the project's issues, beside the site's own comments.
    gh_md=after.replace("GitHub",f"[GitHub]({github})",1) if github else after
    gh_web=html.escape(after).replace("GitHub",f'<a href="{github}">GitHub</a>',1) if github else html.escape(after)
    gh_bb=after.replace("GitHub",f"[url={github}]GitHub[/url]",1) if github else after
    # The Markdown description is CurseForge's: its readers comment on that page.
    md.append(before+f'[report a bug]({data.get("issues_curseforge",url)})'+gh_md)
    web.append("<p>"+html.escape(before)+f'<a href="{url}">report a bug</a>'+gh_web+"</p>")
    bb.append(before+f"[url={url}]report a bug[/url]"+gh_bb+endorse)
    plain.append(data["feedback"]+"\n"+url+("\n"+github if github else ""))
    if data.get("discord_nexus"):
        # Nexus's page alone carries the Discord invitation (20 Dec 2026), between the feedback line and the credit.
        bb.append(data["discord_nexus"])
    paragraph(data["credits"])
    for extension, blocks in [("md",md),("html",web),("bbcode",bb),("txt",plain)]:
        (DEST/f"description.{extension}").write_text("\n\n".join(blocks)+"\n")
    (DEST/"summary.txt").write_text(data["summary"]+"\n")
    # Readable local preview, no script, network assets or publication control.
    (DEST/"preview.html").write_text('''<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>Growing Grounds — local draft</title>
<style>body{margin:0;background:#141d27;color:#e8eef2;font:18px/1.65 sans-serif}main{max-width:896px;margin:0 auto;padding:32px 20px 64px}img{display:block;max-width:100%;height:auto;margin:0 auto}p{margin:20px 0 36px}h2{font-size:26px;margin-top:44px}a{color:#9af5de}p.state{padding:14px 18px;border-left:3px solid #1ee8c2;font-size:14px;color:#bfd5df}</style>
<main>'''+"\n".join(web)+"</main></html>\n")
    # The gallery: the banner's still first (the card), then the pictures of the description.
    gallery=([{"file":"banner/growing-grounds-banner.png","title":"Growing Grounds","caption":banner["alt"]}] if banner else [])
    gallery+=[{"file":s.get("gif") or s["image"],"title":s.get("title","Growing Grounds"),"caption":s["alt"]}
              for s in data["sections"] if s.get("image")]
    gallery+=[{"file":m.get("gif") or m["image"],"title":s["title"],"caption":m["alt"]}
              for s in data["sections"] for m in s.get("media", [])]
    (DEST/"gallery.json").write_text(json.dumps({"state":data["state"],"images":gallery},indent=2)+"\n")
    word_count=sum(len(data.get(k,"").split()) for k in ["intro","install","feedback","credits"])
    word_count+=len(data.get("remove",{}).get("text","").split())
    if how:
        word_count+=sum(len(t.split()) for t in [how["intro"]]+how["steps"]+how["notes"])
    word_count+=sum(len((s.get("lead","")+" "+s.get("text","")).split()) for s in data["sections"])
    if data.get("glance"):
        word_count+=sum(len((i["name"]+" "+i["text"]).split()) for i in data["glance"]["items"])+len(data["glance"]["closing"].split())
    print(json.dumps({"copy_words":word_count,"images":len(gallery),"state":"local draft"}))


RAW="https://raw.githubusercontent.com/leloraxe/Growing-Grounds/{}/assets/showcase"


def publish(commit):
    """The five page files the sites take (publishing/description.*), images cited raw at `commit`, which must hold
    them and be pushed before a site loads the page. CurseForge's HTML takes the GIF beside each WebP that has one
    (Nexus shows a GIF as a still black frame, so its BBCode keeps the WebP). The drafts go back to local paths after."""
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise SystemExit("--publish takes a full 40-character commit hash")
    base=RAW.format(commit)
    build(base)
    web=(DEST/"description.html").read_text()
    curse=web
    # CurseForge's readers report on its own page, not on Nexus's posts.
    data=json.loads((DEST/"content.json").read_text())
    if data.get("issues_curseforge"):
        nexus=f'<a href="{data["issues"]}">report a bug</a>'
        if curse.count(nexus)!=1:
            raise SystemExit("the CurseForge page's report-a-bug link was not found once")
        curse=curse.replace(nexus,f'<a href="{data["issues_curseforge"]}">report a bug</a>')
    for still in sorted(set(re.findall(re.escape(base)+r"/([^\"]+?\.webp)\"",web))):
        if (ROOT/"assets/showcase"/still).with_suffix(".gif").exists():
            curse=curse.replace(f"{base}/{still}\"",f"{base}/{still[:-5]}.gif\"")
    out=ROOT/"publishing"
    for name,text in [("description.bbcode",(DEST/"description.bbcode").read_text()),("description.html",web),
                      ("description-curseforge.html",curse),("description.md",(DEST/"description.md").read_text()),
                      ("description.txt",(DEST/"description.txt").read_text())]:
        (out/name).write_text(text)
    build()


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset-base",help="Optional already-published image base URL; default uses local relative files.")
    parser.add_argument("--sync-readme",action="store_true",help="Update the README introduction, preserving install and technical sections.")
    parser.add_argument("--publish",metavar="COMMIT",help="Write publishing/description.* with images raw at this pushed commit.")
    args=parser.parse_args()
    if args.publish:
        publish(args.publish)
    else:
        build(args.asset_base,args.sync_readme)
