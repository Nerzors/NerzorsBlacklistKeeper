local _, V3 = ...

local News = {}
V3.News = News

local function parse(v)
    v = tostring(v):gsub("%+.*$", "")
    local core, pre = v:match("^([^%-]*)%-(.+)$")
    local nums = {}
    for n in (core or v):gmatch("%d+") do nums[#nums + 1] = tonumber(n) end
    local ids
    if pre then
        ids = {}
        for id in pre:gmatch("[^%.]+") do ids[#ids + 1] = tonumber(id) or id:lower() end
    end
    return nums, ids
end

local RANK = { dev = 1, prealpha = 2, alpha = 3, beta = 4, rc = 5 }
local function comparePre(x, y)
    for i = 1, math.max(#x, #y) do
        local p, q = x[i], y[i]
        if p == nil then return -1 end
        if q == nil then return 1 end
        if p ~= q then
            if type(p) ~= type(q) then return type(p) == "number" and -1 or 1 end
            if type(p) == "string" and RANK[p] and RANK[q] then return RANK[p] < RANK[q] and -1 or 1 end
            return p < q and -1 or 1
        end
    end
    return 0
end

function News.Newer(a, b)
    if not a then return false end
    if not b then return true end
    local na, pa = parse(a)
    local nb, pb = parse(b)
    for i = 1, math.max(#na, #nb) do
        local x, y = na[i] or 0, nb[i] or 0
        if x ~= y then return x > y end
    end
    if not pa then return pb ~= nil end
    if not pb then return false end
    return comparePre(pa, pb) > 0
end

local function state() return V3.db and V3.db.state or {} end

function News.Latest()
    local e = News.ENTRIES[1]
    return e and e.version
end

function News.Unread(version)
    local seen = state().news
    return seen == nil or News.Newer(version, seen)
end

function News.Seen()
    local latest = News.Latest()
    if latest and V3.db then state().news = latest end
end

function News.Text(item)
    if V3.Locale.Current() == "deDE" and item.de then return item.de end
    return item.en or ""
end

local function onFlavor(flavor)
    if not flavor then return true end
    if flavor == "classic" then return V3.flavor ~= "retail" end
    return flavor == V3.flavor
end

local function reachable(go)
    local kind, key = tostring(go):match("^(%a+):?(.*)$")
    if kind == "main" then
        for _, p in ipairs(V3.Main.Pages()) do if p.key == key then return true end end
        return false
    end
    return kind == "settings" or kind == "intro" or kind == "tour"
end

function News.Visible()
    local M, out = V3.Modules, {}
    for _, e in ipairs(News.ENTRIES) do
        local sections = {}
        for _, s in ipairs(e.sections) do
            local items = {}
            for _, item in ipairs(s.items) do
                local m = item.module and M.Get(item.module)
                if onFlavor(item.flavor) and (not item.module or m and M.Installed(m)) then
                    local off = m and not M.Loaded(m) or false
                    local go = off and "settings:modules" or item.go
                    if go and not reachable(go) then go = nil end
                    items[#items + 1] = { text = News.Text(item), module = m, off = off, go = go }
                end
            end
            if #items > 0 then sections[#sections + 1] = { kind = s.kind, items = items } end
        end
        if #sections > 0 then
            out[#out + 1] = { version = e.version, date = e.date, unread = News.Unread(e.version), sections = sections }
        end
    end
    return out
end

function News.Go(target)
    local kind, key = tostring(target):match("^(%a+):?(.*)$")
    if kind == "main" then V3.Main:Open(key)
    elseif kind == "settings" then V3.OpenSettings(key ~= "" and key or nil)
    elseif kind == "intro" then V3.Intro.Start("again")
    elseif kind == "tour" then V3.Tour.Start() end
end

News.ENTRIES = {
    {

        version = "3.0.0-beta.3", date = "2026-12-15",
        sections = {
            {
                kind = "new",
                items = {
                    {
                        en = "Guilds on your blacklist: on the page \"Blacklist\", switch to \"Guilds\", or right-click a player. Their members get a line in the tooltip, a warning in your group, red rows in /who, and their invites are declined.",
                        de = "Gilden auf deiner Blacklist: auf der Seite „Blacklist“ zu „Gilden“ wechseln oder einen Spieler rechts anklicken. Ihre Mitglieder bekommen eine Zeile im Tooltip, eine Warnung in deiner Gruppe, rote Zeilen in /who, und ihre Einladungen werden abgelehnt.",
                        go = "main:blacklist",
                    },
                    {
                        en = "Renamed players: NBK knows a character by its ID and asks when one turns up with a new name. The old names stay on the card and can be searched.",
                        de = "Umbenannte Spieler: NBK erkennt einen Charakter an seiner ID und fragt, wenn er mit neuem Namen auftaucht. Die alten Namen bleiben auf der Karte und lassen sich suchen.",
                        go = "settings:warn",
                    },
                    {
                        en = "\"Still there?\" on the player card: the game tells whether the character still exists.",
                        de = "„Existiert noch?“ auf der Spieler-Karte: Das Spiel sagt, ob es den Charakter noch gibt.",
                        go = "main:blacklist",
                    },
                    {
                        en = "[BL] in the chat before players on your blacklist, a star before remembered ones. Clicking the name still works.",
                        de = "[BL] im Chat vor Spielern deiner Blacklist, ein Stern vor gemerkten. Der Name lässt sich weiter anklicken.",
                        go = "settings:chat",
                    },
                    {
                        en = "Streamer mode: names show their first letter only, notes are hidden. Settings > \"Look\" or /nbk streamer.",
                        de = "Streamer-Modus: Namen zeigen nur ihren ersten Buchstaben, Notizen sind verdeckt. Einstellungen > „Aussehen“ oder /nbk streamer.",
                        go = "settings:look",
                    },
                    {
                        en = "Sharing over Battle.net: your Battle.net friends in this game get your lists, also on other realms and in the other faction. New: \"To your friends\" and the guild list.",
                        de = "Teilen über Battle.net: Deine Battle.net-Freunde in diesem Spiel bekommen deine Listen, auch auf anderen Realms und in der anderen Fraktion. Neu: „An Freunde“ und die Gilden-Liste.",
                        module = "sync", go = "settings:sync",
                    },
                    {
                        en = "\"Who has NBK?\" asks your guild, your group and your Battle.net friends. Only those who switched on \"Show others that I have NBK\" answer; it is off unless you turn it on.",
                        de = "„Wer hat NBK?“ fragt deine Gilde, deine Gruppe und deine Battle.net-Freunde. Antworten tun nur die, die „Anderen zeigen, dass ich NBK habe“ eingeschaltet haben; ab Werk ist es aus.",
                        module = "sync", go = "settings:sync",
                    },
                },
            },
            {
                kind = "changed",
                items = {
                    {
                        en = "Your data gets a new format for the IDs and the guilds. NBK makes a backup first.",
                        de = "Deine Daten bekommen ein neues Format für die IDs und die Gilden. NBK legt vorher eine Sicherung an.",
                    },
                },
            },
        },
    },
    {

        version = "3.0.0-beta.2", date = "2026-12-12",
        sections = {
            {
                kind = "new",
                items = {
                    {
                        en = "Macros with one click: settings > \"Data\" > \"Macros\". A button puts the macro on your mouse, you drop it on an action bar. It adds your target to the blacklist, takes it off, remembers it, or opens NBK.",
                        de = "Makros mit einem Klick: Einstellungen > „Daten“ > „Makros“. Ein Knopf hängt das Makro an deinen Mauszeiger, du legst es auf eine Aktionsleiste. Es setzt dein Ziel auf die Blacklist, nimmt es herunter, merkt es oder öffnet NBK.",
                        go = "settings:data",
                    },
                    {
                        en = "For your own macros: /nbk target add [reason], /nbk target remove and /nbk target remember [1-5] act on your target.",
                        de = "Für eigene Makros: /nbk target add [Grund], /nbk target remove und /nbk target remember [1-5] wirken auf dein Ziel.",
                    },
                    {
                        en = "Planned changes for other characters that run by themselves can now put the players they ignore on your blacklist too: \"Put ignored players on the blacklist too\".",
                        de = "Geplante Änderungen für andere Charaktere, die von selbst laufen, können die Spieler, die sie ignorieren, jetzt auch auf deine Blacklist setzen: „Ignorierte auch auf die Blacklist setzen“.",
                        module = "ignoreManager", go = "settings:ignore",
                    },
                },
            },
            {
                kind = "fixed",
                items = {
                    {
                        en = "A list code with a word after it (\"... thanks!\") is read again instead of counting as damaged.",
                        de = "Ein Listen-Code mit einem Wort dahinter („… danke!“) wird wieder gelesen, statt als beschädigt zu gelten.",
                    },
                },
            },
            {
                kind = "changed",
                items = {
                    {
                        en = "The design \"Midnight\": its purple is a little lighter, so highlighted text stays easy to read.",
                        de = "Das Design „Midnight“: Sein Lila ist etwas heller, damit hervorgehobener Text gut lesbar bleibt.",
                        go = "settings:look",
                    },
                },
            },
        },
    },
    {

        version = "3.0.0-beta.1", date = "2026-12-10",
        sections = {
            {
                kind = "new",
                items = {
                    {
                        en = "NBK 3.0: everything newly ordered, in a look that recalls NBK's first design. The start page shows your group, your newest entries and whom you met again.",
                        de = "NBK 3.0: alles neu geordnet, im Aussehen angelehnt an NBKs erstes Design. Die Startseite zeigt deine Gruppe, deine neuesten Einträge und wen du wiedergetroffen hast.",
                        go = "main:home",
                    },
                    {
                        en = "The player card: reason, notes and every list a player is on, in one place. A click on a name in any list opens it.",
                        de = "Die Spieler-Karte: Grund, Notizen und jede Liste, auf der ein Spieler steht, an einer Stelle. Ein Klick auf einen Namen in einer beliebigen Liste öffnet sie.",
                        go = "main:blacklist",
                    },
                    {
                        en = "One search for all your lists, at the top of the main window. Words count in any order.",
                        de = "Eine Suche über alle deine Listen, oben im Hauptfenster. Die Wörter zählen in jeder Reihenfolge.",
                    },
                    {
                        en = "Settings ordered by task, with a search. Rarely needed options wait under \"Expert options\".",
                        de = "Einstellungen nach Aufgaben geordnet, mit einer Suche. Selten Gebrauchtes wartet unter „Experten-Optionen“.",
                        go = "settings:start",
                    },
                    {
                        en = "An introduction and a tour of five stops. You find both again in the settings under \"Start\".",
                        de = "Eine Einführung und ein Rundgang mit fünf Stationen. Beides findest du in den Einstellungen unter „Start“ wieder.",
                        go = "settings:start",
                    },
                    {
                        en = "NBK speaks eight languages: English, German, French, Spanish (Spain and Mexico), Italian, Portuguese (Brazil) and Russian. You choose it under \"Look\".",
                        de = "NBK spricht acht Sprachen: Englisch, Deutsch, Französisch, Spanisch (Spanien und Mexiko), Italienisch, Portugiesisch (Brasilien) und Russisch. Wählen kannst du sie unter „Aussehen“.",
                        go = "settings:look",
                    },
                    {
                        en = "Rate your group with stars right in its row; recent groups now include groups from the dungeon finder.",
                        de = "Bewerte deine Gruppe mit Sternen direkt in der Zeile; die letzten Gruppen zählen jetzt auch Gruppen aus dem Dungeonbrowser.",
                        module = "people", go = "main:remember",
                    },
                    {
                        en = "The ignore lists of all your characters on one page, with changes planned for their next login.",
                        de = "Die Ignorieren-Listen all deiner Charaktere auf einer Seite, mit Änderungen, die beim nächsten Login kommen.",
                        module = "ignoreManager", go = "main:ignore",
                    },
                    {
                        en = "The page \"Messages\" keeps what NBK hid from muted players.",
                        de = "Die Seite „Nachrichten“ hebt auf, was NBK von stummen Spielern ausgeblendet hat.",
                        module = "chat", go = "main:messages",
                    },
                    {
                        en = "Statistics you can click: a bar opens the blacklist with just these players.",
                        de = "Statistik zum Anklicken: Ein Balken öffnet die Blacklist mit genau diesen Spielern.",
                        go = "main:stats",
                    },
                },
            },
            {
                kind = "changed",
                items = {
                    {
                        en = "Modules are switched in NBK's settings under \"Modules\", no longer in the game's addon list. \"Remember Me\" and \"Recent groups\" are one module now, the statistics a page of the main window.",
                        de = "Module schaltest du in NBKs Einstellungen unter „Module“, nicht mehr in der Addon-Liste des Spiels. „Merken“ und „Letzte Gruppen“ sind jetzt ein Modul, die Statistik eine Seite im Hauptfenster.",
                        go = "settings:modules",
                    },
                    {
                        en = "Removing asks no more; \"Undo\" in the footer takes it back. If you want the question, switch on \"Ask before every removal\".",
                        de = "Entfernen fragt nicht mehr nach; „Rückgängig“ unten im Fenster holt es zurück. Wer die Frage möchte, schaltet „Vor jedem Entfernen fragen“ ein.",
                    },
                    {
                        en = "Several listed players in your group: one window for all of them. In a fight it waits until the fight is over.",
                        de = "Mehrere gelistete Spieler in deiner Gruppe: ein Fenster für alle. Im Kampf wartet es, bis der Kampf vorbei ist.",
                        go = "settings:warn",
                    },
                    {
                        en = "Right-click on a player: add them straight with one of your reasons, and mute or unmute them.",
                        de = "Rechtsklick auf einen Spieler: direkt mit einem deiner Gründe eintragen, und stumm schalten oder wieder laut.",
                    },
                    {
                        en = "A sidebar that folds, or tabs on top if you like.",
                        de = "Eine Seitenleiste, die sich einklappen lässt, oder Reiter oben, wenn du magst.",
                        go = "settings:look",
                    },
                    {
                        en = "Sharing waits while the game locks the chat (boss fights, Mythic+, PvP) and goes on by itself afterwards. If the player you share with is not online, NBK tells you.",
                        de = "Teilen wartet, solange das Spiel den Chat sperrt (Bosskampf, Mythic+, PvP), und geht danach von selbst weiter. Ist der Spieler, mit dem du teilst, nicht online, sagt NBK es dir.",
                        module = "sync",
                    },
                    {
                        en = "While the game locks the chat, muting and the word filter rest: the game hides who wrote then anyway.",
                        de = "Solange das Spiel den Chat sperrt, ruhen Stummschalten und Wortfilter: Wer schreibt, verbirgt das Spiel dann ohnehin.",
                        flavor = "retail",
                    },
                },
            },
            {
                kind = "note",
                items = {
                    {
                        en = "This is a beta. Your data from NBK 2 stays as it was: switch back to release versions in your addon app and NBK 2.5 is there as before. Please report bugs on blacklistkeeper.com or on Discord.",
                        de = "Das ist eine Beta. Deine Daten aus NBK 2 bleiben, wie sie waren: Stellst du deine Addon-App wieder auf Release-Versionen, ist NBK 2.5 da wie vorher. Fehler meldest du bitte auf blacklistkeeper.com oder im Discord.",
                    },
                    {
                        en = "The new languages are machine-translated. Corrections are very welcome.",
                        de = "Die neuen Sprachen sind maschinell übersetzt. Korrekturen sind sehr willkommen.",
                    },
                },
            },
        },
    },
}
