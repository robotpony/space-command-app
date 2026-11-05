# tools/search_world.py <out> <projects> <lines-per-project>: a world for timing search at scale
# (tools/search-bench.sh): git-looking projects, each with a TODO.md of tagged lines, 1 in 7 an idea, drawn
# from a fixed vocabulary with a fixed seed, so "s" … "search" narrow step by step and every run is the same.
import os, random, sys, time
out, projects, lines = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
random.seed(7)
words = ("search sear seal season second secret section select sell send sense set settle shape share sharp shelf shift ship "
         "shop short show side sign simple single site size sketch skip slow small smart snap sort sound source space split "
         "spring stack stage stale start state step stock stop store story stream string strong style sugar sum switch sync "
         "table tag task taste test text theme thread tick time title today token tool top track trade tree trial trim "
         "under undo unit update upload user value view vault watch water wave week weight wheel window word work write "
         "bake bread butter cake chart clean clip code copy crumb dough draft edit file flour focus fold folder grid hugo "
         "index item kitchen label layout link list loaf menu note oven panel parse patch plan post preview queue recipe "
         "rename repo row rye salt scan scope").split()
now = int(time.time())
for p in range(projects):
    folder = os.path.join(out, f"project-{p:04d}")
    os.makedirs(os.path.join(folder, ".git/logs"), exist_ok=True)
    open(os.path.join(folder, ".git/HEAD"), "w").write("ref: refs/heads/main\n")
    open(os.path.join(folder, ".git/config"), "w").write(f"[core]\n\tbare = false\n")
    open(os.path.join(folder, ".git/logs/HEAD"), "w").write(f"0000 1111 Me <me@example.com> {now - p * 3600} -0700\tcommit (initial): Start\n")
    with open(os.path.join(folder, "TODO.md"), "w") as f:
        f.write(f"# Project {p}\n\n")
        for n in range(lines):
            text = " ".join(random.choice(words) for _ in range(random.randint(4, 9))).capitalize()
            tag = "#idea" if n % 7 == 0 else "#todo"
            f.write(f"- [ ] {text} {tag}\n" if tag == "#todo" else f"- {text} {tag}\n")
