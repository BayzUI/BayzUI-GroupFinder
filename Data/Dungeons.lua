local _, ns = ...

ns.Dungeons = {
    { key = "rfc", min = 13, max = 18,
      name = { koKR = "성난불길 협곡", enUS = "Ragefire Chasm", deDE = "Flammenschlund", frFR = "Gouffre de Ragefeu", esES = "Sima Ígnea", ruRU = "Огненная Пропасть", zhCN = "怒焰裂谷", zhTW = "怒焰裂谷" },
      keys = { "성난불길", "성불", "rfc", "ragefire" } },
    { key = "thanes", min = 13, max = 20,
      name = { koKR = "영주의 전당", enUS = "Hall of Thanes", deDE = "Halle der Thanen", frFR = "La salle des Thanes", esES = "Salón de los Feudales", ruRU = "Чертоги танов", zhCN = "领主大厅", zhTW = "族長之廳" },
      keys = { "영주의전당", "영주전당", "영전", "thanes", "hall of thanes" } },
    { key = "wc", min = 15, max = 24,
      name = { koKR = "통곡의 동굴", enUS = "Wailing Caverns", deDE = "Höhlen des Wehklagens", frFR = "Cavernes des Lamentations", esES = "Cuevas de los Lamentos", ruRU = "Пещеры Стенаний", zhCN = "哀嚎洞穴", zhTW = "哀嚎洞穴" },
      keys = { "통곡", "통동", "wc", "wailing" } },
    { key = "rol", min = 15, max = 22,
      name = { koKR = "로데론의 폐허", enUS = "Ruins of Lordaeron", deDE = "Ruinen von Lordaeron", frFR = "Ruines de Lordaeron", esES = "Ruinas de Lordaeron", ruRU = "Руины Лордерона", zhCN = "洛丹伦废墟", zhTW = "羅德隆廢墟" },
      keys = { "로데론의폐허", "로데론폐허", "로데론", "로폐", "rol", "ruins of lordaeron" } },
    { key = "dm", min = 17, max = 26,
      name = { koKR = "죽음의 폐광", enUS = "Deadmines", deDE = "Todesminen", frFR = "Mortemines", esES = "Minas de la Muerte", ruRU = "Мертвые копи", zhCN = "死亡矿井", zhTW = "死亡礦坑" },
      keys = { "죽음의폐광", "죽폐", "폐광", "dm", "vc", "deadmines", "deadmine" } },
    { key = "sfk", min = 20, max = 30,
      name = { koKR = "그림자송곳니 성채", enUS = "Shadowfang Keep", deDE = "Burg Schattenfang", frFR = "Donjon d’Ombrecroc", esES = "Castillo de Colmillo Oscuro", ruRU = "Крепость Темного Клыка", zhCN = "影牙城堡", zhTW = "影牙城堡" },
      keys = { "그림자송곳니", "송곳니", "그송", "성채", "sfk", "shadowfang" } },
    { key = "bfd", min = 24, max = 32,
      name = { koKR = "검은심연 나락", enUS = "Blackfathom Deeps", deDE = "Blackfathom-Tiefe", frFR = "Profondeurs de Brassenoire", esES = "Cavernas de Brazanegra", ruRU = "Непроглядная Пучина", zhCN = "黑暗深渊", zhTW = "黑澗深淵" },
      keys = { "검은심연", "검심", "심연", "bfd", "blackfathom" } },
    { key = "stocks", min = 24, max = 32,
      name = { koKR = "스톰윈드 지하감옥", enUS = "Stormwind Stockades", deDE = "Verlies von Stormwind", frFR = "Prison de Hurlevent", esES = "Mazmorras de Ventormenta", ruRU = "Тюрьма Штормграда", zhCN = "暴风城监狱", zhTW = "暴風城監獄" },
      keys = { "지하감옥", "스톰감옥", "감옥", "stocks", "stockade", "stock" } },
    { key = "excav", min = 26, max = 33,
      name = { koKR = "발굴 현장: 저습지", enUS = "Excavation Site: Wetlands", deDE = "Ausgrabungsstätte: Sumpfland", frFR = "Excavations : les Paluns", esES = "Excavación: Los Humedales", ruRU = "Раскопки: Болотина", zhCN = "挖掘场：湿地", zhTW = "挖掘場：濕地" },
      keys = { "발굴현장", "발굴", "저습지", "excavation", "excav" } },
    { key = "dala", min = 28, max = 35,
      name = { koKR = "달라란", enUS = "City of Dalaran", deDE = "Dalaran", frFR = "Cité de Dalaran", esES = "Ciudad de Dalaran", ruRU = "Даларан", zhCN = "达拉然城", zhTW = "達拉然城" },
      keys = { "달라란", "dalaran", "dala" } },
    { key = "gnomer", min = 29, max = 38,
      name = { koKR = "놈리건", enUS = "Gnomeregan", deDE = "Gnomeregan", frFR = "Gnomeregan", esES = "Gnomeregan", ruRU = "Гномреган", zhCN = "诺莫瑞根", zhTW = "諾姆瑞根" },
      keys = { "놈리건", "놈리", "gnomer", "gnomeregan" } },
    { key = "rfk", min = 29, max = 38,
      name = { koKR = "가시덩굴 우리", enUS = "Razorfen Kraul", deDE = "Kral von Razorfen", frFR = "Kraal de Tranchebauge", esES = "Horado Rajacieno", ruRU = "Лабиринты Иглошкурых", zhCN = "剃刀沼泽", zhTW = "剃刀沼澤" },
      keys = { "가시덩굴우리", "가시우리", "가덩우리", "rfk", "kraul" } },
    { key = "sm", min = 30, max = 46,
      name = { koKR = "붉은십자군 수도원", enUS = "Scarlet Monastery", deDE = "Das Scharlachrote Kloster", frFR = "Monastère Écarlate", esES = "Monasterio Escarlata", ruRU = "Монастырь Алого ордена", zhCN = "血色修道院", zhTW = "血色修道院" },
      keys = { "붉은십자군", "수도원", "붉십", "sm", "scarlet", "monastery" } },
    { key = "smgy", parent = "sm", min = 30, max = 38,
      name = { koKR = "수도원 묘지", enUS = "SM Graveyard", deDE = "Kloster: Friedhof", frFR = "Monastère : Cimetière", esES = "Monasterio: Cementerio", ruRU = "Монастырь: Кладбище", zhCN = "血色墓地", zhTW = "血色墓地" },
      keys = { "묘지", "smgy", "sm gy", "gy", "graveyard" } },
    { key = "smlib", parent = "sm", min = 33, max = 41,
      name = { koKR = "수도원 도서관", enUS = "SM Library", deDE = "Kloster: Bibliothek", frFR = "Monastère : Bibliothèque", esES = "Monasterio: Biblioteca", ruRU = "Монастырь: Библиотека", zhCN = "血色图书馆", zhTW = "血色圖書館" },
      keys = { "도서관", "smlib", "sm lib", "lib", "library" } },
    { key = "smarm", parent = "sm", min = 36, max = 44,
      name = { koKR = "수도원 무기고", enUS = "SM Armory", deDE = "Kloster: Waffenkammer", frFR = "Monastère : Armurerie", esES = "Monasterio: Armería", ruRU = "Монастырь: Оружейная", zhCN = "血色军械库", zhTW = "血色軍械庫" },
      keys = { "무기고", "smarm", "sm arm", "arm", "armory", "armoury" } },
    { key = "smcath", parent = "sm", min = 38, max = 46,
      name = { koKR = "수도원 대성당", enUS = "SM Cathedral", deDE = "Kloster: Kathedrale", frFR = "Monastère : Cathédrale", esES = "Monasterio: Catedral", ruRU = "Монастырь: Собор", zhCN = "血色大教堂", zhTW = "血色大教堂" },
      keys = { "대성당", "성당", "smcath", "sm cath", "cath", "cathedral" } },
    { key = "drowned", min = 35, max = 42,
      name = { koKR = "가라앉은 도시", enUS = "The Drowned City", deDE = "Die Versunkene Stadt", frFR = "La cité Submergée", esES = "La Ciudad Sumergida", ruRU = "Затонувший город", zhCN = "沉没之城", zhTW = "沉沒之城" },
      keys = { "가라앉은도시", "drowned city", "drowned" } },
    { key = "rfd", min = 37, max = 46,
      name = { koKR = "가시덩굴 구릉", enUS = "Razorfen Downs", deDE = "Hügel von Razorfen", frFR = "Souilles de Tranchebauge", esES = "Zahúrda Rajacieno", ruRU = "Курганы Иглошкурых", zhCN = "剃刀高地", zhTW = "剃刀高地" },
      keys = { "가시덩굴구릉", "가시구릉", "구릉", "rfd", "downs" } },
    { key = "krol", min = 40, max = 47,
      name = { koKR = "크롤도크 보루", enUS = "Krol'dok Stronghold", deDE = "Feste Krol'dok", frFR = "Bastion Krol’dok", esES = "Bastión Krol'dok", ruRU = "Крепость Крол'док", zhCN = "克罗多克要塞", zhTW = "克羅多克要塞" },
      keys = { "크롤도크", "크롤", "kroldok", "krol'dok", "krol" } },
    { key = "ulda", min = 41, max = 51,
      name = { koKR = "울다만", enUS = "Uldaman", deDE = "Uldaman", frFR = "Uldaman", esES = "Uldaman", ruRU = "Ульдаман", zhCN = "奥达曼", zhTW = "奧達曼" },
      keys = { "울다만", "울다", "ulda", "uldaman", "uld" } },
    { key = "zf", min = 44, max = 54,
      name = { koKR = "줄파락", enUS = "Zul'Farrak", deDE = "Zul'Farrak", frFR = "Zul’Farrak", esES = "Zul'Farrak", ruRU = "Зул'Фаррак", zhCN = "祖尔法兰克", zhTW = "祖爾法拉克" },
      keys = { "줄파락", "줄파", "zf", "zul'farrak", "zulfarrak", "farrak" } },
    { key = "mara", min = 46, max = 55,
      name = { koKR = "마라우돈", enUS = "Maraudon", deDE = "Maraudon", frFR = "Maraudon", esES = "Maraudon", ruRU = "Мародон", zhCN = "玛拉顿", zhTW = "瑪拉頓" },
      keys = { "마라우돈", "마라", "mara", "maraudon" } },
    { key = "alcaz", min = 48, max = 55,
      name = { koKR = "알카즈 감옥", enUS = "Alcaz Prison", deDE = "Gefängnis von Alcaz", frFR = "Prison d’Alcaz", esES = "Prisión de Alcaz", ruRU = "Тюрьма Алькац", zhCN = "奥卡兹监狱", zhTW = "奧卡茲監獄" },
      keys = { "알카즈", "alcaz" } },
    { key = "st", min = 50, max = 60,
      name = { koKR = "가라앉은 사원(아탈학카르 신전)", enUS = "Sunken Temple", deDE = "Versunkener Tempel", frFR = "Temple englouti", esES = "Templo Sumergido", ruRU = "Затонувший храм", zhCN = "沉没的神庙", zhTW = "沉沒的神廟" },
      keys = { "아탈학카르", "아탈", "가라앉은사원", "가라앉은 사원", "st", "sunken temple", "sunken" } },
    { key = "brd", min = 52, max = 60,
      name = { koKR = "검은바위 나락", enUS = "Blackrock Depths", deDE = "Schwarzfelstiefen", frFR = "Profondeurs de Rochenoire", esES = "Profundidades de Roca Negra", ruRU = "Глубины Черной горы", zhCN = "黑石深渊", zhTW = "黑石深淵" },
      keys = { "검은바위나락", "검바나락", "검나", "나락", "brd", "blackrock depths" } },
    { key = "lbrs", min = 55, max = 60,
      name = { koKR = "검은바위 첨탑 하층", enUS = "Lower Blackrock Spire", deDE = "Untere Schwarzfelsspitze", frFR = "Bas du pic Rochenoire", esES = "Cumbre de Roca Negra Inferior", ruRU = "Нижняя часть пика Черной горы", zhCN = "黑石塔下层", zhTW = "黑石塔下層" },
      keys = { "첨탑하층", "검첨하", "하층", "lbrs", "lower spire" } },
    { key = "blackmaw", min = 55, max = 60,
      name = { koKR = "검은아귀 요새", enUS = "Blackmaw Hold", deDE = "Schwarzschlundfeste", frFR = "Repaire des Noiregueules", esES = "Bastión Faucenegra", ruRU = "Крепость Черночревов", zhCN = "黑喉要塞", zhTW = "黑喉要塞" },
      keys = { "검은아귀", "blackmaw" } },
    { key = "dmaul", min = 54, max = 60,
      name = { koKR = "혈투의 전장", enUS = "Dire Maul", deDE = "Düsterbruch", frFR = "Haches-Tripes", esES = "La Masacre", ruRU = "Забытый город", zhCN = "厄运之槌", zhTW = "厄運之槌" },
      keys = { "혈투의전장", "혈투", "dire maul", "diremaul" } },
    { key = "dme", parent = "dmaul", min = 54, max = 60,
      name = { koKR = "혈투의 전장 - 동쪽", enUS = "Dire Maul - East", deDE = "Düsterbruch - Ost", frFR = "Haches-Tripes - Est", esES = "La Masacre - Este", ruRU = "Забытый город: восток", zhCN = "厄运之槌 - 东", zhTW = "厄運之槌 - 東方" },
      keys = { "혈투동", "혈투 동", "dme", "dm east", "dm:e" } },
    { key = "dmw", parent = "dmaul", min = 56, max = 60,
      name = { koKR = "혈투의 전장 - 서쪽", enUS = "Dire Maul - West", deDE = "Düsterbruch - West", frFR = "Haches-Tripes - Ouest", esES = "La Masacre - Oeste", ruRU = "Забытый город: запад", zhCN = "厄运之槌 - 西", zhTW = "厄運之槌 - 西方" },
      keys = { "혈투서", "혈투 서", "dmw", "dm west", "dm:w" } },
    { key = "dmn", parent = "dmaul", min = 56, max = 60,
      name = { koKR = "혈투의 전장 - 북쪽", enUS = "Dire Maul - North", deDE = "Düsterbruch - Nord", frFR = "Haches-Tripes - Nord", esES = "La Masacre - Norte", ruRU = "Забытый город: север", zhCN = "厄运之槌 - 北", zhTW = "厄運之槌 - 北方" },
      keys = { "혈투북", "혈투 북", "dmn", "dm north", "dm:n", "tribute", "공물" } },
    { key = "ubrs", min = 59, max = 60, groupSize = 10,
      name = { koKR = "검은바위 첨탑 상층", enUS = "Upper Blackrock Spire", deDE = "Obere Schwarzfelsspitze", frFR = "Sommet du pic Rochenoire", esES = "Cumbre de Roca Negra Superior", ruRU = "Верхняя часть пика Черной горы", zhCN = "黑石塔上层", zhTW = "黑石塔上層" },
      keys = { "첨탑상층", "검첨상", "상층", "ubrs", "upper spire" } },
    { key = "strat", min = 58, max = 60,
      name = { koKR = "스트라솔름", enUS = "Stratholme", deDE = "Stratholme", frFR = "Stratholme", esES = "Stratholme", ruRU = "Стратхольм", zhCN = "斯坦索姆", zhTW = "斯坦索姆" },
      keys = { "스트라솔름", "스트라솔룸", "스트솔", "스트라", "솔름", "솔룸", "strat", "stratholme" } },
    { key = "stratlive", parent = "strat", min = 58, max = 60,
      name = { koKR = "스트라솔름 - 정문", enUS = "Stratholme - Main Gate", deDE = "Stratholme - Haupttor", frFR = "Stratholme - Grande porte", esES = "Stratholme - Puerta principal", ruRU = "Стратхольм - Главные врата", zhCN = "斯坦索姆 - 正门", zhTW = "斯坦索姆 - 正門" },
      keys = { "스트라솔름정문", "스트라정문", "솔름정문", "솔룸정문", "스칼렛스트라솔름", "strat live" } },
    { key = "stratud", parent = "strat", min = 58, max = 60,
      name = { koKR = "스트라솔름 - 정비용 입구", enUS = "Stratholme - Service Entrance", deDE = "Stratholme - Dienstboteneingang", frFR = "Stratholme - Entrée de service", esES = "Stratholme - Entrada de servicio", ruRU = "Стратхольм - Черный ход", zhCN = "斯坦索姆 - 后门", zhTW = "斯坦索姆 - 後門" },
      keys = { "스트라솔름정비용입구", "스트라솔름후문", "스트라후문", "솔름후문", "솔룸후문", "솔름정비용입구", "strat ud" } },
    { key = "scholo", min = 58, max = 60,
      name = { koKR = "스칼로맨스", enUS = "Scholomance", deDE = "Scholomance", frFR = "Scholomance", esES = "Scholomance", ruRU = "Некроситет", zhCN = "通灵学院", zhTW = "通靈學院" },
      keys = { "스칼로맨스", "스칼로멘스", "스칼로", "스칼", "scholo", "scholomance" } },
    { key = "shaper", min = 58, max = 60,
      name = { koKR = "구체자의 정원", enUS = "The Shaper's Terrace", deDE = "Terrasse des Formers", frFR = "La terrasse du Façonneur", esES = "El Bancal del Creador", ruRU = "Терраса Создателя", zhCN = "塑造者之台", zhTW = "塑造者殿堂" },
      keys = { "구체자의정원", "구체자", "shaper", "shaper's terrace", "shapers terrace" } },
    { key = "barrow-deeps", min = 60, max = 60, raidSize = 10,
      name = { koKR = "지하굴", enUS = "The Barrow Deeps", deDE = "Grabhügeltiefen", frFR = "Profondeurs des tertres", esES = "Profundidades del Túmulo", ruRU = "Глубины Курганов", zhCN = "兽穴深渊", zhTW = "獸穴深淵" },
      keys = { "지하굴", "지하심굴", "지하심층굴", "지하동굴", "심굴", "움브리노스", "barrow deeps", "barrow", "umbrinoth" } },
    { key = "hyjal-summit", min = 60, max = 60, raidSize = 20,
      name = { koKR = "하이잘 정상", enUS = "Hyjal Summit", deDE = "Hyjalgipfel", frFR = "Sommet d’Hyjal", esES = "La Cima Hyjal", ruRU = "Вершина Хиджала", zhCN = "海加尔峰", zhTW = "海加爾峰" },
      keys = { "하이잘정상", "하이잘산정상", "하이잘", "하잘", "hyjal summit", "hyjal" } },
    { key = "onyxia", min = 60, max = 60, raidSize = 40,
      name = { koKR = "오닉시아의 둥지", enUS = "Onyxia's Lair", deDE = "Onyxias Hort", frFR = "Repaire d’Onyxia", esES = "Guarida de Onyxia", ruRU = "Логово Ониксии", zhCN = "奥妮克希亚的巢穴", zhTW = "奧妮克希亞的巢穴" },
      keys = { "오닉시아의둥지", "오닉시아", "오닉", "onyxia's lair", "onyxia", "ony" } },
}

ns.DungeonByKey = {}
for index, dungeon in ipairs(ns.Dungeons) do
    dungeon.order = index
    ns.DungeonByKey[dungeon.key] = dungeon
end

ns.EXTRA_CATEGORIES = { "quest", "other" }

function ns:GetDungeonName(key)
    local dungeon = self.DungeonByKey[key]
    if not dungeon then
        if key == "quest" then return self:L("catQuest") end
        if key == "other" then return self:L("catOther") end
        return tostring(key or "")
    end
    local lang = self:GetActiveLang()
    return dungeon.name[lang] or dungeon.name.enUS or key
end

function ns:GetDungeonLevels(key)
    local dungeon = self.DungeonByKey[key]
    if not dungeon then return "" end
    if dungeon.raidSize then return tostring(dungeon.min) end
    return dungeon.min .. "-" .. dungeon.max
end

function ns:GetGroupCapacity(key)
    local dungeon = self.DungeonByKey[key]
    return dungeon and (dungeon.raidSize or dungeon.groupSize) or 5
end

function ns:DungeonFitsLevel(key, level)
    local dungeon = self.DungeonByKey[key]
    if not dungeon then return false end
    level = level or self.PlayerLevel()
    if dungeon.raidSize then return level >= dungeon.min end
    return level >= dungeon.min - 1 and level <= dungeon.max + 1
end

function ns:SuggestDungeon(level)
    level = level or self.PlayerLevel()
    local best, bestDist, upcoming
    for _, dungeon in ipairs(self.Dungeons) do
        if not dungeon.raidSize and dungeon.key ~= "sm" and dungeon.key ~= "dmaul" then
            if level >= dungeon.min and level <= dungeon.max then
                local dist = math.abs(level - (dungeon.min + dungeon.max) / 2)
                if not bestDist or dist < bestDist then best, bestDist = dungeon, dist end
            elseif level < dungeon.min and not upcoming then
                upcoming = dungeon
            end
        end
    end
    local pick = best or upcoming or self.Dungeons[#self.Dungeons]
    return pick.key
end
