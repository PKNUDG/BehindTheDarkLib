-- ========================================================
-- RAREST THAI WORD : BEHIND THE DARK UI + AUTO PLAY + TOP 5
-- ========================================================
repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local MsgRemote = Remotes:WaitForChild("Msg")
local RequestRemote = Remotes:WaitForChild("Request")

-- Safe Reload / Cleanup old instance
if _G.BehindTheDark_RTWInstance then
    pcall(function()
        _G.BehindTheDark_RTWInstance.Cleanup()
    end)
end

local Controller = {
    Running = true,
    Connections = {},
    Window = nil,
}
_G.BehindTheDark_RTWInstance = Controller

local function cleanup()
    Controller.Running = false
    for _, conn in ipairs(Controller.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Controller.Connections)
end
Controller.Cleanup = cleanup

-- Load BehindTheDarkLib
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/PKNUDG/BehindTheDarkLib/main/BehindTheDarkLib.luau?v=" .. os.time()))()

-- ========================================================
-- LEARNED WORDS CACHE (PERSISTENT)
-- ========================================================
local LEARNED_FILE = "BehindTheDark_RTW_Learned.json"
local learnedDB = {} -- [promptOrId] = { [word] = { pts = number, tier = string, count = number } }

local function loadLearned()
    if type(isfile) == "function" and type(readfile) == "function" and isfile(LEARNED_FILE) then
        local ok, data = pcall(function()
            return HttpService:JSONDecode(readfile(LEARNED_FILE))
        end)
        if ok and type(data) == "table" then
            learnedDB = data
        end
    end
end

local function saveLearned()
    if type(writefile) == "function" then
        pcall(function()
            writefile(LEARNED_FILE, HttpService:JSONEncode(learnedDB))
        end)
    end
end

loadLearned()

-- ========================================================
-- CURATED ULTRA-RARE THAI WORDS DATABASE (10+ PER CATEGORY, ALL 117)
-- ========================================================
local RARE_WORDS_BY_ID = {
    fruit = {"มะขวิด", "มะสัง", "ลูกหว้า", "ตะขบ", "มะเม่า", "มะพลับ", "ละมุดสีดา", "มะดัน", "มะพูด", "มะกอกน้ำ"},
    animal4 = {"สมเสร็จ", "เลียงผา", "กูปรี", "ละมั่ง", "เก้งหม้อ", "ชะมดเช็ด", "พังพอน", "อีเห็น", "กระจง", "หมาใน"},
    province = {"บึงกาฬ", "หนองบัวลำภู", "อำนาจเจริญ", "อุทัยธานี", "สิงห์บุรี", "แม่ฮ่องสอน", "มุกดาหาร", "อ่างทอง", "ชัยนาท", "ยโสธร"},
    dessert = {"จ่ามงกุฎ", "เสน่ห์จันทร์", "บุหลันดั้นเมฆ", "ทองเอก", "ดาราทอง", "ช่อม่วง", "พระพาย", "เกสรลำเจียก", "สัมปันนี", "อาลัว"},
    thaifood = {"แกงรัญจวน", "แสร้งว่า", "หลนเต้าเจี้ยว", "แกงบวน", "ข้าวแช่", "น้ำพริกลงเรือ", "หมูโสร่ง", "แกงคั่วหอยขม", "เมี่ยงคำ", "ล่าเตียง"},
    color = {"สีหงชาด", "สีมอคราม", "สีขาบ", "สีเม็ดมะปราง", "สีกลีบบัว", "สีนวลจันทร์", "สีหงเสน", "สีเขียวมรกต", "สีน้ำเงินคราม", "สีส้มแสด"},
    job = {"นักอักษรศาสตร์", "นักธรณีวิทยา", "นักมานุษยวิทยา", "นักคณิตศาสตร์ประกันภัย", "หมอตำแย", "สัปเหร่อ", "ช่างทอง", "นักโบราณคดี", "นักสมุทรศาสตร์", "นักภูมิศาสตร์"},
    asia = {"ทาจิกิสถาน", "เติร์กเมนิสถาน", "คีร์กีซสถาน", "ภูฏาน", "ติมอร์เลสเต", "มัลดีฟส์", "บาห์เรน", "บรูไน", "โอมาน", "อุซเบกิสถาน"},
    sport = {"สควอช", "เคอร์ลิง", "ปัญจกีฬา", "ลาครอส", "คริกเก็ต", "โปโลน้ำ", "ฟันดาบ", "โบว์ลิ่ง", "แฮนด์บอล", "ไตรกีฬา"},
    instrument = {"จะเข้", "ซอสามสาย", "ปี่ชวา", "ตะโพน", "ระนาดทุ้ม", "ฆ้องมอญ", "ขลุ่ยหลิบ", "ซออู้", "กลองทัด", "กระจับปี่"},
    vegetable = {"ผักปลัง", "ผักหวานป่า", "สายบัว", "ยอดมะระ", "ผักกูด", "กระเจี๊ยบเขียว", "ชะอม", "ดอกแค", "ผักติ้ว", "ขี้เหล็ก"},
    bathroom = {"หินขัดตัว", "ใยบวบ", "ลูกเหม็น", "ที่ขัดส้วม", "ขันน้ำ", "สายชำระ", "พรมเช็ดเท้า", "ที่แขวนผ้า", "แปรงขัดพื้น", "ที่วางสบู่"},
    sea = {"พะยูน", "แมงดาทะเล", "ปลิงทะเล", "ดอกไม้ทะเล", "หอยงวงช้าง", "กระเบนราหู", "ม้าน้ำ", "เม่นทะเล", "หอยเม่น", "ปูเสฉวน"},
    bird = {"นกเงือก", "นกกระเรียน", "นกแต้วแล้ว", "นกกาเหว่า", "นกออก", "นกพญาไฟ", "นกจาบคา", "นกกระสา", "นกตบยุง", "นกกางเขน"},
    vehicle = {"เรือสำเภา", "รถราง", "เกวียน", "สามล้อถีบ", "รถบดถนน", "เรือหางยาว", "เรือแจว", "รถลาก", "เรือใบ", "บอลลูน"},
    appliance = {"เครื่องดูดความชื้น", "เครื่องอบผ้า", "เครื่องล้างจาน", "เครื่องกรองอากาศ", "เตารีดไอน้ำ", "เครื่องทำน้ำอุ่น", "เครื่องปิ้งขนมปัง", "เครื่องสกัดน้ำผลไม้", "พัดลมไอเย็น", "เครื่องดูดฝุ่น"},
    body = {"ลิ้นไก่", "ไหปลาร้า", "สะบ้า", "ตาตุ่ม", "กกหู", "ลูกกระเดือก", "ข้อมือ", "ข้อศอก", "แผ่นหลัง", "นิ้วก้อย"},
    flower = {"ดอกบุนนาค", "ดอกสารภี", "ดอกพุดซ้อน", "ดอกกระดังงา", "ดอกปีบ", "ดอกราชพฤกษ์", "ดอกแก้ว", "ดอกลำดวน", "ดอกจำปี", "ดอกซ่อนกลิ่น"},
    drink = {"น้ำมะตูม", "น้ำกระเจี๊ยบ", "น้ำอัญชัน", "น้ำใบเตย", "โอเลี้ยง", "ชาชัก", "น้ำลำไย", "น้ำจับเลี้ยง", "น้ำเก๊กฮวย", "น้ำตาลสด"},
    festival = {"วันพืชมงคล", "ประเพณีผีตาโขน", "วันสารทไทย", "วันอาสาฬหบูชา", "วันวิสาขบูชา", "วันปิยมหาราช", "วันจักรี", "วันมาฆบูชา", "ประเพณีบุญบั้งไฟ", "วันเข้าพรรษา"},
    insect = {"แมลงทับ", "จิงโจ้น้ำ", "ด้วงกว่าง", "ตั๊กแตนตำข้าว", "แมลงช้าง", "มวน", "จิ้งหรีด", "แมลงปอ", "ด้วงสาคู", "เพลี้ย"},
    classroom = {"วงเวียน", "แปรงลบกระดาน", "ชอล์ก", "ไม้บรรทัดเหล็ก", "โปรเจกเตอร์", "กระดานดำ", "พู่กัน", "ลูกโลก", "กบเหลาดินสอ", "กระดานไวท์บอร์ด"},
    yellow = {"ดอกคูณ", "ขมิ้น", "ฟักทอง", "หมวกนิรภัย", "ข้าวโพด", "มะม่วงสุก", "เลมอน", "เนย", "ดอกทานตะวัน", "ลูกเทนนิส"},
    seaprovince = {"สตูล", "ระนอง", "ตราด", "พังงา", "ชุมพร", "จันทบุรี", "ประจวบคีรีขันธ์", "นครศรีธรรมราช", "สุราษฎร์ธานี", "เพชรบุรี"},
    emotion = {"ปิติ", "อาลัย", "หดหู่", "ตระหนก", "ริษยา", "ประหม่า", "อิ่มเอม", "กระวนกระวาย", "เวทนา", "ซาบซึ้ง"},
    char_onepiece = {"คาเวนดิช", "บาโธโลมีโอ", "เปโรสเปโร", "เบจ", "คาตาคุริ", "มัลโก้", "เรย์ลี่", "คร็อกโคไดล์", "โมเรีย", "จินเบ"},
    char_demonslayer = {"เกียวเม", "โอบาไน", "ซาเนมิ", "มุอิจิโร่", "มิตสึริ", "โคคุชิโบ", "อุซุย", "โดมะ", "อาคาสะ", "กิยู"},
    char_naruto = {"ชิซุย", "คิมิมาโร่", "ดารุย", "ซาบุสะ", "ชิโนะ", "เทนเทน", "โคนัน", "คิบะ", "เนจิ", "กาอาระ"},
    marvel = {"มูนไนท์", "เบลด", "โกสต์ไรเดอร์", "วิชั่น", "ฟอลคอน", "วอสป์", "ชิฮัลค์", "ไซคลอปส์", "เดดพูล", "สตาร์ลอร์ด"},
    green = {"ใบตอง", "มะระ", "ต้นกระบองเพชร", "มรกต", "แตงกวา", "ผักบุ้ง", "กบ", "ถั่วฝักยาว", "ใบเตย", "ชะอม"},
    apps = {"เทเลแกรม", "กูเกิลแมปส์", "ช้อปปี้", "ลาซาด้า", "แกร็บ", "ไลน์แมน", "ดิสคอร์ด", "สโปติฟาย", "เน็ตฟลิกซ์", "ทวิตเตอร์"},
    japanfood = {"โอโคโนมิยากิ", "อูนางิ", "ทงคัตสึ", "โอเด้ง", "สุกี้ยากี้", "เทมปุระ", "ชาบู", "ทาโกะยากิ", "อุด้ง", "คัตสึด้ง"},
    themepark = {"เฮอริเคน", "ไวกิ้ง", "รถบั๊ม", "ล่องแก่ง", "บ้านผีสิง", "ชิงช้าสวรรค์", "ม้าหมุน", "รถไฟเหาะ", "ทอร์นาโด", "สกายโคสเตอร์"},
    schoolplace = {"ห้องโสต", "ห้องธุรการ", "สหกรณ์", "หอประชุม", "ห้องพยาบาล", "ห้องสมุด", "โรงยิม", "ห้องวิทยาศาสตร์", "ห้องพักครู", "โรงอาหาร"},
    hotpot = {"ฟองเต้าหู้", "สาหร่ายวากาเมะ", "เต้าหู้ปลา", "วุ้นเส้น", "เห็ดเข็มทอง", "เกี๊ยวปลา", "หมูสไลซ์", "ลูกชิ้นกุ้ง", "ปูอัด", "ผักกาดขาว"},
    fridge = {"กะปิ", "ปลาร้า", "น้ำปลา", "แยม", "เนย", "กิมจิ", "โยเกิร์ต", "มัสตาร์ด", "ซอสมะเขือเทศ", "พริกแกง"},
    koreanfood = {"ซุนดูบูจิเก", "จาจังมยอน", "ซัมกเยทัง", "พุลโกกิ", "คิมบับ", "ต็อกบกกี", "บิบิมบับ", "จัมปง", "กิมจิ", "ไก่ทอดเกาหลี"},
    horn = {"เลียงผา", "ละมั่ง", "แรด", "กวาง", "แพะ", "ควาย", "วัว", "แกะ", "กระทิง", "กูปรี"},
    hospital = {"ปรอทวัดไข้", "เครื่องวัดความดัน", "หูฟังแพทย์", "เปลเข็น", "น้ำเกลือ", "รถเข็น", "ผ้าพันแผล", "เข็มฉีดยา", "ถุงมือยาง", "สำลี"},
    kpop = {"อูจี", "ซึลกิ", "จีฮโย", "มินกยู", "แทมิน", "คาริน่า", "วอนยอง", "ซูจี", "เจนนี่", "ลิซ่า"},
    myth = {"เหมราช", "กิเลน", "กินรี", "นาค", "ครุฑ", "ฟีนิกซ์", "มังกร", "เพกาซัส", "เซนทอร์", "ยักษ์"},
    fish = {"ปลากระโห้", "ปลาบึก", "ปลาสลิด", "ปลากะพง", "ปลาหมอ", "ปลาช่อน", "ปลาดุก", "ปลานิล", "ปลาทับทิม", "ปลาแซลมอน"},
    westernfood = {"รีซอตโต้", "ฟิชแอนด์ชิปส์", "ลาซานญ่า", "คาร์โบนาร่า", "สเต๊ก", "พาสต้า", "เบอร์เกอร์", "สปาเกตตี", "พิซซ่า", "ซีซาร์สลัด"},
    bakery = {"เดนิช", "ซินนามอนโรล", "เอแคลร์", "มาการอง", "ทาร์ตไข่", "ครัวซองต์", "บราวนี่", "เค้ก", "โดนัท", "พัฟ"},
    mall = {"ตู้คีบตุ๊กตา", "ฟู้ดคอร์ท", "บันไดเลื่อน", "ลานจอดรถ", "ร้านทอง", "ธนาคาร", "โรงภาพยนตร์", "ซูเปอร์มาร์เก็ต", "ร้านหนังสือ", "ร้านขายยา"},
    thorny = {"สละ", "หนามเตย", "มะกรูด", "เม่น", "กระบองเพชร", "ทุเรียน", "กุหลาบ", "เฟื่องฟ้า", "ระกำ", "งิ้ว"},
    sour = {"ตะลิงปลิง", "มะเฟือง", "มะยม", "เสาวรส", "มะขาม", "ส้มโอ", "มะนาว", "สับปะรด", "มะม่วงเปรี้ยว", "กระเจี๊ยบ"},
    tools = {"เลื่อยลันดา", "ประแจเลื่อน", "คีมล็อก", "ตลับเมตร", "ไขควง", "ค้อน", "สว่าน", "สิ่ว", "กบไสไม้", "ระดับน้ำ"},
    alphabet = {"ฆ", "ฌ", "ฎ", "ฏ", "ฐ", "ฑ", "ฒ", "ณ", "ฬ", "ศ"},
    chores = {"ขัดห้องน้ำ", "เช็ดกระจก", "รีดผ้า", "กวาดบ้าน", "ถูบ้าน", "ล้างจาน", "ซักผ้า", "รดน้ำต้นไม้", "พับผ้า", "เช็ดโต๊ะ"},
    sick = {"งูสวัด", "กรดไหลย้อน", "ทอนซิลอักเสบ", "ไมเกรน", "ไข้เลือดออก", "ภูมิแพ้", "ไข้หวัด", "ท้องเสีย", "ปวดฟัน", "ตาแดง"},
    eggs = {"ตุ่นปากเป็ด", "ตัวเงินตัวทอง", "เต่าทะเล", "นกกระจอกเทศ", "จระเข้", "เป็ด", "งู", "ไก่", "กบ", "จิ้งจก"},
    market = {"ตาชั่ง", "เขียงหมู", "พริกแกง", "ถุงก๊อบแก๊บ", "แม่ค้า", "ปลาร้า", "ผักชี", "กะปิ", "กุ้งแห้ง", "มะนาว"},
    stickyrice = {"ไส้กรอกอีสาน", "ตับหวาน", "น้ำตกหมู", "คอหมูย่าง", "หมูปิ้ง", "ไก่ย่าง", "ส้มตำ", "แจ่วบอง", "ลาบหมู", "เนื้อแดดเดียว"},
    number100 = {"73", "89", "47", "61", "97", "37", "53", "83", "43", "67"},
    ballondor = {"ริวัลโด", "เนดเวด", "เชฟเชนโก", "กาก้า", "โมดริช", "เบนเซมา", "โรดรี", "ฟิโก้", "ซีดาน", "โรนัลดินโญ่"},
    foreignmovie = {"กลาดิเอเตอร์", "อินเซปชั่น", "พาราไซต์", "ชอว์แชงค์", "อินเตอร์สเตลลาร์", "อวตาร", "ไททานิค", "แฮร์รี่พอตเตอร์", "เดอะเมทริกซ์", "โจ๊กเกอร์"},
    somtam = {"เม็ดกระถิน", "ปูดอง", "หน่อไม้", "ขนมจีน", "ถั่วลิสง", "ปลาร้า", "มะเขือเทศ", "พริกขี้หนู", "มะละกอ", "กุ้งแห้ง"},
    noodle = {"ก๋วยจั๊บ", "ขนมจีนน้ำยา", "เย็นตาโฟ", "ก๋วยเตี๋ยวเรือ", "บะหมี่เกี๊ยว", "ราดหน้า", "ผัดซีอิ๊ว", "ก๋วยเตี๋ยวต้มยำ", "ข้าวซอย", "หมี่กรอบ"},
    icecream = {"รัมเรซิน", "เผือก", "มิ้นท์ช็อก", "กะทิ", "ทุเรียน", "ชาเขียว", "มะม่วง", "วานิลลา", "ช็อกโกแลต", "สตรอว์เบอร์รี"},
    breakfast = {"ไข่กระทะ", "ต้มเลือดหมู", "ปาท่องโก๋", "โจ๊กหมู", "ข้าวต้ม", "น้ำเต้าหู้", "แซนวิช", "ข้าวเหนียวหมูปิ้ง", "คอร์นเฟลกส์", "ขนมปังปิ้ง"},
    fried = {"เผือกทอด", "หอยจ๊อ", "ทอดมันปลากราย", "ปอเปี๊ยะทอด", "หมูกรอบ", "ไก่ทอด", "เฟรนช์ฟรายส์", "กล้วยทอด", "ลูกชิ้นทอด", "เกี๊ยวทอด"},
    eggmenu = {"ไข่ลูกเขย", "ไข่ยัดไส้", "ไข่พะโล้", "ไข่ตุ๋น", "ไข่ข้น", "ไข่เจียว", "ไข่ดาว", "ไข่ต้ม", "ไข่ลวก", "ยำไข่ดาว"},
    zoo = {"สมเสร็จ", "เมียร์แคท", "ลีเมอร์", "คาปิบารา", "แรด", "ฮิปโป", "ยีราฟ", "ม้าลาย", "จิงโจ้", "สิงโต"},
    pet = {"ชูการ์ไกลเดอร์", "เฟอร์เรท", "แกสบี้", "เม่นแคระ", "แฮมสเตอร์", "กระต่าย", "แมว", "สุนัข", "นกแก้ว", "ปลาทอง"},
    flying = {"แมลงปอ", "ค้างคาว", "นกฮูก", "เหยี่ยว", "ผีเสื้อ", "นกอินทรี", "ผึ้ง", "นกพิราบ", "แมลงวัน", "ยุง"},
    tail = {"แมงป่อง", "จิงโจ้", "จระเข้", "กระรอก", "ลิง", "แมว", "สุนัข", "เสือ", "หนู", "จิ้งจก"},
    zodiac = {"มะโรง", "มะเส็ง", "ระกา", "กุน", "ฉลู", "วอก", "จอ", "ขาล", "เถาะ", "มะเมีย"},
    tree = {"ต้นพะยูง", "ต้นตะเคียน", "ต้นหูกวาง", "ต้นสัก", "ต้นโพธิ์", "ต้นไทร", "ต้นมะพร้าว", "ต้นมะม่วง", "ต้นกล้วย", "ต้นไผ่"},
    airport = {"สายพานรับกระเป๋า", "บอร์ดดิ้งพาส", "หอบังคับการ", "ตม.", "เกท", "เครื่องสแกน", "รันเวย์", "เคาน์เตอร์เช็คอิน", "เลานจ์", "รถเข็นกระเป๋า"},
    seasoning = {"ซอสหอยนางรม", "ซีอิ๊วดำ", "ผงชูรส", "น้ำส้มสายชู", "พริกไทย", "น้ำปลา", "เกลือ", "น้ำตาล", "ซอสปรุงรส", "พริกป่น"},
    language = {"ภาษาบาสก์", "ภาษาตากาล็อก", "ภาษาอูรดู", "ภาษาสวาฮิลี", "ภาษาเขมร", "ภาษาพม่า", "ภาษาลาว", "ภาษาเวียดนาม", "ภาษาฝรั่งเศส", "ภาษาเยอรมัน"},
    camping = {"สมอบก", "เตาแก๊สสนาม", "ถุงนอน", "ตะเกียง", "ยากันยุง", "เต็นท์", "ไฟฉาย", "เสื่อ", "กระติกน้ำ", "มีดพับ"},
    africa = {"โมซัมบิก", "บอตสวานา", "นามิเบีย", "มาดากัสการ์", "เอธิโอเปีย", "เคนยา", "โมร็อกโก", "อียิปต์", "ไนจีเรีย", "แอฟริกาใต้"},
    namerica = {"คอสตาริกา", "กัวเตมาลา", "จาเมกา", "คิวบา", "ปานามา", "ฮอนดูรัส", "บาฮามาส", "เม็กซิโก", "แคนาดา", "สหรัฐอเมริกา"},
    samerica = {"อุรุกวัย", "ปารากวัย", "เอกวาดอร์", "โบลิเวีย", "เวเนซุเอลา", "โคลอมเบีย", "ชิลี", "เปรู", "อาร์เจนตินา", "บราซิล"},
    oceania = {"ปาปัวนิวกินี", "ฟิจิ", "ซามัว", "ตองกา", "วานูอาตู", "ปาเลา", "คิริบาส", "นิวซีแลนด์", "ออสเตรเลีย", "ตูวาลู"},
    element = {"ทังสเตน", "แกลเลียม", "ซิลิเนียม", "บิสมัท", "อาร์กอน", "นีออน", "โพแทสเซียม", "แคลเซียม", "เหล็ก", "ทองคำ"},
    proverb = {"เข็นครกขึ้นภูเขา", "ตำน้ำพริกละลายแม่น้ำ", "ขี่ช้างจับตั๊กแตน", "วัวหายล้อมคอก", "น้ำขึ้นให้รีบตัก", "ไก่เห็นตีนงู งูเห็นนมไก่", "กบในกะลาครอบ", "ช้างตายทั้งตัวเอาใบบัวปิด"},
    univ = {"มหาวิทยาลัยแม่ฟ้าหลวง", "มหาวิทยาลัยนเรศวร", "มหาวิทยาลัยวลัยลักษณ์", "มหาวิทยาลัยทักษิณ", "มหาวิทยาลัยพะเยา", "มหาวิทยาลัยขอนแก่น", "มหาวิทยาลัยเชียงใหม่", "มหาวิทยาลัยธรรมศาสตร์", "จุฬาลงกรณ์มหาวิทยาลัย", "มหาวิทยาลัยเกษตรศาสตร์"},
    venom = {"แมงกะพรุนกล่อง", "ปลาปักเป้า", "ตะขาบ", "แมงป่อง", "งูจงอาง", "งูเห่า", "ผึ้ง", "ต่อ", "แตน", "แมงมุมแม่ม่ายดำ"},
    smelly = {"สะตอ", "ปลาร้า", "กะปิ", "ทุเรียน", "ถุงเท้า", "ขยะ", "ส้วม", "ท่อระบายน้ำ", "ไข่เน่า", "ปลาดุก"},
    birthday = {"พลุกระดาษ", "หมวกปาร์ตี้", "การ์ดอวยพร", "เทียนวันเกิด", "ลูกโป่ง", "เค้ก", "ของขวัญ", "สายรุ้ง", "ขนม", "น้ำอัดลม"},
    bkk = {"สัมพันธวงศ์", "ป้อมปราบศัตรูพ่าย", "บางคอแหลม", "ยานนาวา", "คลองสาน", "บางรัก", "สาทร", "ปทุมวัน", "จตุจักร", "ลาดพร้าว"},
    europe = {"ลักเซมเบิร์ก", "เอสโตเนีย", "สโลวีเนีย", "โครเอเชีย", "ไอซ์แลนด์", "ฟินแลนด์", "นอร์เวย์", "สวิตเซอร์แลนด์", "สวีเดน", "เดนมาร์ก"},
    space = {"เนบิวลา", "อุกกาบาต", "ดาวหาง", "หลุมดำ", "กาแล็กซี", "ดาวพฤหัสบดี", "ดาวเสาร์", "ดาวอังคาร", "ดวงจันทร์", "ดวงอาทิตย์"},
    kitchen = {"กระชอน", "สากกะเบือ", "ตะหลิว", "ทัพพี", "เขียง", "หม้อ", "กระทะ", "มีด", "จาน", "ชาม"},
    bedroom = {"โคมไฟหัวเตียง", "ผ้าปูที่นอน", "หมอนข้าง", "ตู้เสื้อผ้า", "ผ้าห่ม", "เตียง", "หมอน", "โต๊ะเครื่องแป้ง", "นาฬิกาปลุก", "ผ้าม่าน"},
    subject = {"นาฏศิลป์", "ทัศนศิลป์", "การงานอาชีพ", "สุขศึกษา", "ประวัติศาสตร์", "ฟิสิกส์", "เคมี", "ชีววิทยา", "คณิตศาสตร์", "ภาษาไทย"},
    clothes = {"เอี๊ยม", "กางเกงสแล็ค", "เสื้อกั๊ก", "เสื้อคลุม", "กระโปรง", "เสื้อเชิ้ต", "กางเกงยีนส์", "เสื้อยืด", "กางเกงขาสั้น", "ชุดนอน"},
    store = {"ซาลาเปา", "สเลอปี้", "ไส้กรอก", "ข้าวกล่อง", "บะหมี่กึ่งสำเร็จรูป", "ขนมปัง", "น้ำดื่ม", "นม", "ขนมจีบ", "กาแฟ"},
    stationery = {"น้ำยาลบคำผิด", "คลิปหนีบกระดาษ", "ที่เย็บกระดาษ", "ปากกาเน้นข้อความ", "ไม้บรรทัด", "ยางลบ", "ดินสอ", "ปากกา", "สมุด", "กรรไกร"},
    wheels = {"สเก็ตบอร์ด", "รถแทรกเตอร์", "รถเข็น", "รถไฟ", "จักรยาน", "มอเตอร์ไซค์", "รถยนต์", "รถเมล์", "รถบรรทุก", "รถตุ๊กตุ๊ก"},
    premierleague = {"เดอบรอยน์", "ฟานไดจ์ค", "ซาก้า", "โรดรี", "บรูโน่", "ฮาแลนด์", "ซาลาห์", "ซนฮึงมิน", "พาลเมอร์", "อเล็กซานเดอร์ อาร์โนลด์"},
    weather = {"น้ำค้างแข็ง", "ลูกเห็บ", "พายุทอร์นาโด", "หมอก", "รุ้งกินน้ำ", "ฟ้าผ่า", "ฝนตก", "ฟ้าร้อง", "ลมแรง", "แดดออก"},
    round = {"ลูกปิงปอง", "ลูกแก้ว", "ลูกโลก", "นาฬิกาแขวน", "จาน", "ล้อรถ", "ลูกบอล", "เหรียญ", "แตงโม", "ส้ม"},
    red = {"พริกชี้ฟ้า", "ทับทิม", "เชอร์รี", "มะเขือเทศ", "แอปเปิล", "สตรอว์เบอร์รี", "เลือด", "กุหลาบแดง", "แตงโม", "รถดับเพลิง"},
    beach = {"ครีมกันแดด", "เสื่อ", "แว่นกันแดด", "ห่วงยาง", "รองเท้าแตะ", "ผ้าเช็ดตัว", "หมวก", "ชุดว่ายน้ำ", "ร่ม", "กล้องถ่ายรูป"},
    shape = {"สี่เหลี่ยมคางหมู", "แปดเหลี่ยม", "หกเหลี่ยม", "ทรงกระบอก", "วงรี", "สามเหลี่ยม", "สี่เหลี่ยม", "วงกลม", "ห้าเหลี่ยม", "ทรงกรวย"},
    thaigame = {"รีรีข้าวสาร", "มอญซ่อนผ้า", "งูกินหาง", "หมากเก็บ", "เป่ากบ", "กระโดดยาง", "ซ่อนแอบ", "วิ่งเปี้ยว", "ตีจับ", "ตั้งเต"},
    ghost = {"กระหัง", "กระสือ", "ปอบ", "เปรต", "กุมารทอง", "นางตานี", "แม่นาค", "ผีอำ", "ผีตาโขน", "ผีกระสือ"},
    literature = {"สินสมุทร", "สุวรรณมัจฉา", "ม้านิลมังกร", "หนุมาน", "ทศกัณฐ์", "ขุนแผน", "พระอภัยมณี", "นางวันทอง", "สังข์ทอง", "รามเกียรติ์"},
    wings = {"แมลงปอ", "ค้างคาว", "เทวดา", "เครื่องบิน", "ผีเสื้อ", "นก", "ผึ้ง", "แมลงวัน", "ยุง", "ไก่"},
    wood = {"ตะเกียบ", "เขียง", "ครก", "ไม้กวาด", "ตู้", "โต๊ะ", "เก้าอี้", "ดินสอ", "ไม้บรรทัด", "บันได"},
    templefair = {"สาวน้อยตกน้ำ", "สอยดาว", "ปาโป่ง", "ชิงช้าสวรรค์", "ยิงปืน", "สายไหม", "ลูกชิ้น", "ม้าหมุน", "รถบั๊ม", "บ้านผีสิง"},
    month = {"พฤศจิกายน", "กุมภาพันธ์", "พฤษภาคม", "กรกฎาคม", "กันยายน", "มกราคม", "ธันวาคม", "มีนาคม", "เมษายน", "ตุลาคม"},
    anime = {"สไตน์เกท", "โค้ดกีอัส", "กินทามะ", "โมบิลสูทกันดั้ม", "นารูโตะ", "วันพีช", "ดาบพิฆาตอสูร", "มหาเวทย์ผนึกมาร", "ผ่าพิภพไททัน", "โคนัน"},
    animechar = {"คิรัวร์", "เลวี", "ซาโตรุ", "อาเนีย", "ลูฟี่", "นารูโตะ", "ทันจิโร่", "โกคู", "ซาสึเกะ", "เอเรน"},
    pokemon = {"เก็งก้า", "ลูคาริโอ", "ชาร์ลิซาร์ด", "อีวุย", "มิวทู", "ปิกาจู", "คาบิกอน", "ฟุชิงิดาเนะ", "เซนิกาเมะ", "ฮิโตคาเงะ"},
    cartoonmovie = {"โซล", "เอนคันโต้", "โมอาน่า", "โคโค่", "ทอยสตอรี่", "โฟรเซ่น", "ชเร็ค", "มอนสเตอร์อิงค์", "นีโม", "ไลออนคิง"},
    toy = {"เบย์เบลด", "ทามาก็อตจิ", "กันพลา", "อาร์ตทอย", "เลโก้", "ตุ๊กตา", "รถบังคับ", "สไลม์", "รูบิค", "การ์ดเกม"},
    game = {"มอนสเตอร์ฮันเตอร์", "สตรีทไฟเตอร์", "มายคราฟ", "วาโลแรนต์", "โรบล็อกซ์", "ฟีฟาย", "อาร์โอวี", "พับจี", "เกนชินอิมแพค", "ลีกออฟเลเจนด์"},
    roblox = {"เบรดบอล", "บล็อกซ์ฟุต", "ดอร์ส", "บรู๊คเฮเวน", "อดอปมี", "เพ็ทซิม", "อานิเมะดีเฟนเดอร์", "ฟิช", "มอร์เดอร์มิสเทอรี", "ทาวเวอร์ออฟเฮลล์"},
    rovhero = {"คิลกรอธ", "ไอริ", "ทูเลน", "นาครอส", "แวน", "ยอร์น", "บัตเตอร์ฟลาย", "ลิโป้", "อาเธอร์", "คิกซี่"},
    minecraft = {"แอกโซลอเติล", "วิทเชอร์", "เอนเดอร์แมน", "ครีปเปอร์", "มังกรเอนเดอร์", "หินออบซิเดียน", "เพชร", "ซอมบี้", "สเกลเลตัน", "หมู"},
    thaisinger = {"เจฟ ซาเตอร์", "โบกี้ไลอ้อน", "อิ้งค์ วรันธร", "นนท์ ธนนท์", "เป๊ก ผลิตโชค", "ปาล์มมี่", "เบิร์ด ธงไชย", "แสตมป์ อภิวัชร์", "เดอะทอยส์", "ก้อง ห้วยไร่"},
    thaimovie = {"ร่างทรง", "สัปเหร่อ", "หลานม่า", "ฉลาดเกมส์โกง", "พี่มากพระโขนง", "แฟนฉัน", "องค์บาก", "ต้มยำกุ้ง", "ไอฟายแต๊งกิ้ว", "รถไฟฟ้ามาหานะเธอ"},
}

-- Map prompt text -> id using book API (async so startup never blocks)
local promptToId = {}
task.spawn(function()
    pcall(function()
        local book = RequestRemote:InvokeServer("book")
        if type(book) == "table" and type(book.list) == "table" then
            for _, item in ipairs(book.list) do
                if type(item.prompt) == "string" and type(item.id) == "string" then
                    promptToId[item.prompt] = item.id
                end
            end
        end
    end)
end)

local function resolvePromptKey(promptText)
    if not promptText or promptText == "" then return nil end
    if promptToId[promptText] then
        return promptToId[promptText]
    end
    for p, id in pairs(promptToId) do
        if string.find(promptText, p, 1, true) or string.find(p, promptText, 1, true) then
            return id
        end
    end
    return promptText
end

-- Returns top candidates: { { word = string, tag = string, score = number } }
local function getTopWordsForPrompt(promptText)
    local key = resolvePromptKey(promptText)
    local seen = {}
    local learnedList = {}

    local function collectLearned(bucketKey)
        local bucket = bucketKey and learnedDB[bucketKey]
        if type(bucket) == "table" then
            for word, info in pairs(bucket) do
                if not seen[word] and type(info) == "table" then
                    seen[word] = true
                    table.insert(learnedList, {
                        word = word,
                        pts = info.pts or 0,
                        tier = info.tier or "learned",
                        tag = string.format("★ %d แต้ม", info.pts or 0),
                    })
                end
            end
        end
    end

    collectLearned(key)
    collectLearned(promptText)

    table.sort(learnedList, function(a, b)
        return a.pts > b.pts
    end)

    local results = {}
    for _, item in ipairs(learnedList) do
        table.insert(results, item)
    end

    local curated = key and RARE_WORDS_BY_ID[key]
    if curated then
        for idx, word in ipairs(curated) do
            if not seen[word] then
                seen[word] = true
                table.insert(results, {
                    word = word,
                    pts = 115 - idx, -- Untried curated words sit above low-scoring (<100) learned words
                    tier = "curated",
                    tag = idx <= 3 and "ตำนาน/แรร์" or "หายาก",
                })
            end
        end
    end

    table.sort(results, function(a, b)
        return (a.pts or 0) > (b.pts or 0)
    end)

    return results
end

-- ========================================================
-- GAME STATE & ACTIONS
-- ========================================================
local states = {
    AutoPlay = false,
    AutoJoinBot = false,
    AutoDelay = 1,
    RandomDelay = false,
}

local currentMatch = {
    active = false,
    round = 0,
    rounds = 0,
    prompt = "",
    cat = "",
    startsAt = 0,
    endsAt = 0,
    locked = false,
    lockedAnswer = nil,
    candidates = {},
}

local statusLabelRef = nil
local promptLabelRef = nil
local top5ButtonLabels = {}

local function setStatus(text)
    if statusLabelRef then
        statusLabelRef.Text = text
    end
end

local function submitWord(word)
    if not word or word == "" then return false, "empty" end
    local ok, res = pcall(function()
        return RequestRemote:InvokeServer("submit", word)
    end)
    if ok and type(res) == "table" then
        if res.ok then
            currentMatch.locked = true
            currentMatch.lockedAnswer = res.answer or word
            setStatus("✔ ล็อกคำตอบแล้ว: " .. tostring(currentMatch.lockedAnswer))
            pcall(function()
                local MatchUI = require(LocalPlayer.PlayerScripts.Client.MatchUI)
                if MatchUI and MatchUI.forceLocked then
                    MatchUI.forceLocked(currentMatch.lockedAnswer)
                end
            end)
            return true, res
        end
        return false, res.reason or "rejected", res.suggest
    end
    return false, "error"
end

local function refreshTop5UI()
    local candidates = getTopWordsForPrompt(currentMatch.prompt)
    currentMatch.candidates = candidates

    if promptLabelRef then
        if currentMatch.prompt ~= "" then
            local catPrefix = (currentMatch.cat ~= "" and ("[" .. currentMatch.cat .. "] ") or "")
            promptLabelRef.Text = catPrefix .. currentMatch.prompt
        else
            promptLabelRef.Text = "กำลังรอคำถาม..."
        end
    end

    for i = 1, 10 do
        local lbl = top5ButtonLabels[i]
        if lbl then
            local item = candidates[i]
            if item then
                lbl.Text = string.format("#%d  %s  (%s)", i, item.word, item.tag)
            else
                lbl.Text = string.format("#%d  —", i)
            end
        end
    end
end

local function runAutoPlayForRound(roundNum, startsAt)
    if not states.AutoPlay then return end
    task.spawn(function()
        local chosenDelay = states.AutoDelay
        if states.RandomDelay then
            chosenDelay = math.random(50, 200) / 10
        end
        local maxSafe = math.max(1, (currentMatch.endsAt or (startsAt + 25)) - (startsAt or workspace:GetServerTimeNow()) - 1.5)
        chosenDelay = math.min(chosenDelay, maxSafe)

        local waitUntilStart = math.max(0, (startsAt or 0) - workspace:GetServerTimeNow())
        local totalWait = waitUntilStart + chosenDelay
        if states.RandomDelay then
            setStatus(string.format("🎲 สุ่มดีเลย์ %.1f วิ (รอตอบ...)", chosenDelay))
        else
            setStatus(string.format("⏳ รอดีเลย์ %.1f วิ...", chosenDelay))
        end
        if totalWait > 0 then
            task.wait(totalWait)
        end
        if not Controller.Running or not states.AutoPlay then return end
        if currentMatch.round ~= roundNum or currentMatch.locked then return end

        local candidates = currentMatch.candidates
        if #candidates == 0 then
            setStatus("⚠ ไม่พบคำในคลังสำหรับข้อนี้")
            return
        end

        for idx, item in ipairs(candidates) do
            if not Controller.Running or not states.AutoPlay or currentMatch.round ~= roundNum or currentMatch.locked then
                return
            end
            setStatus(string.format("🤖 กำลังส่ง #%d: %s", idx, item.word))
            local success, reason, suggest = submitWord(item.word)
            if success then
                return
            end
            if reason == "suggest" and type(suggest) == "string" and suggest ~= "" then
                task.wait(0.35)
                local ok2 = submitWord(suggest)
                if ok2 then return end
            end
            task.wait(0.4)
        end
    end)
end

local function joinBotTable()
    setStatus("🤖 กำลังเข้าโต๊ะบอท...")
    local ok, res = pcall(function()
        return RequestRemote:InvokeServer("quickPlay", { cat = "bot" })
    end)
    if ok and type(res) == "table" and res.ok then
        task.wait(0.3)
        pcall(function()
            RequestRemote:InvokeServer("fillBots")
        end)
        setStatus("✔ เข้าโต๊ะบอทแล้ว")
    else
        setStatus("⏳ รอคิว / อยู่ในโต๊ะแล้ว")
    end
end

-- ========================================================
-- BUILD BEHIND THE DARK UI
-- ========================================================
local Window = Library.CreateWindow({
    Title = "RAREST THAI WORD",
    Name = "BehindTheDark_RarestThaiWord",
    Size = UDim2.fromOffset(700, 505),
    OnUnload = cleanup,
})
Controller.Window = Window

local mainTab = Window:CreateTab("Main")
local miscTab = Window:CreateTab("Misc")
local leftCol = mainTab:GetColumn("Left")
local rightCol = mainTab:GetColumn("Right")

miscTab:CreateActionButton("Left", "Hide / Show (RShift)", 0, Color3.fromRGB(195, 150, 250), Color3.fromRGB(62, 22, 98), function()
    if Window.ToggleVisibility then Window:ToggleVisibility() end
end)

-- Left Column Controls
mainTab:CreateToggle("Left", "Auto Play (เล่นอัตโนมัติ)", 0, {
    On = Color3.fromRGB(70, 220, 120),
    Off = Color3.fromRGB(195, 150, 250),
}, false, function(val)
    states.AutoPlay = val
    if val then
        setStatus("🤖 Auto Play: เปิดใช้งาน")
        if currentMatch.active and not currentMatch.locked and currentMatch.prompt ~= "" then
            runAutoPlayForRound(currentMatch.round, currentMatch.startsAt)
        end
    else
        setStatus("⏸ Auto Play: ปิดอยู่")
    end
end)

-- Auto Delay Slider (1 - 20s) in BehindTheDark 3D style
local sliderCard = Instance.new("Frame")
sliderCard.Name = "AutoDelaySlider"
sliderCard.Size = UDim2.new(1, 0, 0, 52)
sliderCard.Position = UDim2.fromOffset(0, 50)
sliderCard.BackgroundColor3 = Color3.fromRGB(64, 24, 102)
sliderCard.BorderSizePixel = 0
sliderCard.ZIndex = 6
sliderCard.Parent = leftCol
Instance.new("UICorner", sliderCard).CornerRadius = UDim.new(0, 12)
local scStroke = Instance.new("UIStroke", sliderCard)
scStroke.Thickness = 2.5
scStroke.Color = Color3.fromRGB(22, 5, 36)

local sliderLabel = Instance.new("TextLabel")
sliderLabel.Size = UDim2.new(1, -16, 0, 20)
sliderLabel.Position = UDim2.fromOffset(8, 4)
sliderLabel.BackgroundTransparency = 1
sliderLabel.Text = "Auto Delay: 1 วิ (1-20)"
sliderLabel.TextColor3 = Color3.fromRGB(255, 240, 160)
sliderLabel.TextSize = 13
sliderLabel.Font = Enum.Font.FredokaOne
sliderLabel.TextXAlignment = Enum.TextXAlignment.Left
sliderLabel.ZIndex = 7
sliderLabel.Parent = sliderCard

local trackBg = Instance.new("TextButton")
trackBg.Size = UDim2.new(1, -20, 0, 14)
trackBg.Position = UDim2.fromOffset(10, 28)
trackBg.BackgroundColor3 = Color3.fromRGB(30, 10, 50)
trackBg.BorderSizePixel = 0
trackBg.AutoButtonColor = false
trackBg.Text = ""
trackBg.ZIndex = 7
trackBg.Parent = sliderCard
Instance.new("UICorner", trackBg).CornerRadius = UDim.new(1, 0)
local tbStroke = Instance.new("UIStroke", trackBg)
tbStroke.Thickness = 2
tbStroke.Color = Color3.fromRGB(16, 3, 26)

local trackFill = Instance.new("Frame")
trackFill.Size = UDim2.fromScale(0, 1)
trackFill.BackgroundColor3 = Color3.fromRGB(255, 205, 65)
trackFill.BorderSizePixel = 0
trackFill.ZIndex = 8
trackFill.Parent = trackBg
Instance.new("UICorner", trackFill).CornerRadius = UDim.new(1, 0)

local knob = Instance.new("Frame")
knob.Size = UDim2.fromOffset(18, 18)
knob.AnchorPoint = Vector2.new(0.5, 0.5)
knob.Position = UDim2.new(0, 0, 0.5, 0)
knob.BackgroundColor3 = Color3.fromRGB(255, 245, 190)
knob.BorderSizePixel = 0
knob.ZIndex = 9
knob.Parent = trackBg
Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
local kStroke = Instance.new("UIStroke", knob)
kStroke.Thickness = 2
kStroke.Color = Color3.fromRGB(22, 5, 36)

local sliderDragging = false
local function setSliderFromAlpha(alpha)
    alpha = math.clamp(alpha, 0, 1)
    local val = math.floor(1 + alpha * 19 + 0.5)
    states.AutoDelay = val
    local snappedAlpha = (val - 1) / 19
    trackFill.Size = UDim2.fromScale(snappedAlpha, 1)
    knob.Position = UDim2.new(snappedAlpha, 0, 0.5, 0)
    sliderLabel.Text = string.format("Auto Delay: %d วิ (1-20)", val)
end

local function updateSliderFromInput(input)
    local absPos = trackBg.AbsolutePosition.X
    local absSize = math.max(1, trackBg.AbsoluteSize.X)
    setSliderFromAlpha((input.Position.X - absPos) / absSize)
end

table.insert(Controller.Connections, trackBg.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        sliderDragging = true
        updateSliderFromInput(input)
    end
end))
table.insert(Controller.Connections, UserInputService.InputChanged:Connect(function(input)
    if sliderDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        updateSliderFromInput(input)
    end
end))
table.insert(Controller.Connections, UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        sliderDragging = false
    end
end))
setSliderFromAlpha(0)

mainTab:CreateToggle("Left", "สุ่มเวลาดีเลย์ (5-20 วิ)", 108, {
    On = Color3.fromRGB(70, 220, 120),
    Off = Color3.fromRGB(195, 150, 250),
}, false, function(val)
    states.RandomDelay = val
    setStatus(val and "🎲 สุ่มดีเลย์ 5-20 วิ: เปิดใช้งาน" or "⏱ ใช้ดีเลย์ตามหลอดเลื่อน")
end)

mainTab:CreateToggle("Left", "Auto Join Bot (เข้าโต๊ะบอท)", 158, {
    On = Color3.fromRGB(70, 220, 120),
    Off = Color3.fromRGB(195, 150, 250),
}, false, function(val)
    states.AutoJoinBot = val
    if val and not currentMatch.active then
        task.spawn(joinBotTable)
    end
end)

mainTab:CreateActionButton("Left", "ส่งคำอันดับ 1 ทันที (Submit #1)", 208, Color3.fromRGB(60, 195, 120), Color3.fromRGB(90, 230, 145), function()
    local best = currentMatch.candidates[1]
    if best then
        submitWord(best.word)
    else
        setStatus("⚠ ยังไม่มีคำแนะนำ")
    end
end)

mainTab:CreateActionButton("Left", "เข้าโต๊ะบอทเดี๋ยวนี้ (Join Bot)", 258, Color3.fromRGB(70, 150, 240), Color3.fromRGB(105, 180, 255), function()
    task.spawn(joinBotTable)
end)

-- Status Box in Left Column
local statusBox = Instance.new("Frame")
statusBox.Size = UDim2.new(1, 0, 0, 62)
statusBox.Position = UDim2.fromOffset(0, 308)
statusBox.BackgroundColor3 = Color3.fromRGB(52, 18, 84)
statusBox.BorderSizePixel = 0
statusBox.ZIndex = 6
statusBox.Parent = leftCol
Instance.new("UICorner", statusBox).CornerRadius = UDim.new(0, 12)
local sbStroke = Instance.new("UIStroke", statusBox)
sbStroke.Thickness = 2.5
sbStroke.Color = Color3.fromRGB(22, 5, 36)

statusLabelRef = Instance.new("TextLabel")
statusLabelRef.Size = UDim2.new(1, -16, 1, -12)
statusLabelRef.Position = UDim2.fromOffset(8, 6)
statusLabelRef.BackgroundTransparency = 1
statusLabelRef.Text = "พร้อมใช้งาน · รอเริ่มรอบ..."
statusLabelRef.TextColor3 = Color3.fromRGB(255, 240, 160)
statusLabelRef.TextSize = 14
statusLabelRef.Font = Enum.Font.FredokaOne
statusLabelRef.TextWrapped = true
statusLabelRef.TextXAlignment = Enum.TextXAlignment.Left
statusLabelRef.TextYAlignment = Enum.TextYAlignment.Top
statusLabelRef.ZIndex = 7
statusLabelRef.Parent = statusBox

-- Right Column: Current Prompt + Top 5 Words
local promptBox = Instance.new("Frame")
promptBox.Size = UDim2.new(1, 0, 0, 62)
promptBox.Position = UDim2.fromOffset(0, 0)
promptBox.BackgroundColor3 = Color3.fromRGB(64, 24, 102)
promptBox.BorderSizePixel = 0
promptBox.ZIndex = 6
promptBox.Parent = rightCol
Instance.new("UICorner", promptBox).CornerRadius = UDim.new(0, 12)
local pbStroke = Instance.new("UIStroke", promptBox)
pbStroke.Thickness = 2.5
pbStroke.Color = Color3.fromRGB(22, 5, 36)

promptLabelRef = Instance.new("TextLabel")
promptLabelRef.Size = UDim2.new(1, -16, 1, -10)
promptLabelRef.Position = UDim2.fromOffset(8, 5)
promptLabelRef.BackgroundTransparency = 1
promptLabelRef.Text = "กำลังรอคำถาม..."
promptLabelRef.TextColor3 = Color3.fromRGB(255, 235, 120)
promptLabelRef.TextSize = 15
promptLabelRef.Font = Enum.Font.FredokaOne
promptLabelRef.TextWrapped = true
promptLabelRef.TextScaled = true
promptLabelRef.ZIndex = 7
promptLabelRef.Parent = promptBox

local top10Scroll = Instance.new("ScrollingFrame")
top10Scroll.Name = "Top10Scroll"
top10Scroll.Size = UDim2.new(1, 0, 1, -70)
top10Scroll.Position = UDim2.fromOffset(0, 70)
top10Scroll.BackgroundTransparency = 1
top10Scroll.BorderSizePixel = 0
top10Scroll.ScrollBarThickness = 6
top10Scroll.CanvasSize = UDim2.fromOffset(0, 10 * 50 + 6)
top10Scroll.ZIndex = 6
top10Scroll.Parent = rightCol
if Library.ApplyCartoonScrollbar then
    Library.ApplyCartoonScrollbar(top10Scroll)
end

local slotColors = {
    {Color3.fromRGB(235, 170, 30), Color3.fromRGB(255, 205, 65)},  -- #1 Gold
    {Color3.fromRGB(220, 150, 25), Color3.fromRGB(245, 190, 55)},  -- #2 Gold
    {Color3.fromRGB(160, 75, 235), Color3.fromRGB(190, 110, 255)}, -- #3 Epic
    {Color3.fromRGB(145, 65, 220), Color3.fromRGB(175, 95, 240)},  -- #4 Epic
    {Color3.fromRGB(60, 145, 235), Color3.fromRGB(95, 175, 255)},  -- #5 Rare
    {Color3.fromRGB(50, 130, 215), Color3.fromRGB(85, 160, 235)},  -- #6 Rare
    {Color3.fromRGB(70, 185, 110), Color3.fromRGB(105, 220, 140)}, -- #7 Good
    {Color3.fromRGB(60, 165, 95),  Color3.fromRGB(90, 200, 125)},  -- #8 Good
    {Color3.fromRGB(125, 105, 155), Color3.fromRGB(160, 140, 190)}, -- #9 Backup
    {Color3.fromRGB(110, 90, 140), Color3.fromRGB(145, 125, 175)}, -- #10 Backup
}

for i = 1, 10 do
    local yPos = (i - 1) * 50
    local c = slotColors[i]
    local btn = Window:CreateActionButton(top10Scroll, string.format("#%d  —", i), yPos, c[1], c[2], function()
        local item = currentMatch.candidates[i]
        if item then
            submitWord(item.word)
        end
    end)
    local lbl = btn:FindFirstChildWhichIsA("TextLabel")
    if lbl then
        lbl.TextScaled = true
        top5ButtonLabels[i] = lbl
    end
end

-- ========================================================
-- REMOTE EVENT LISTENERS
-- ========================================================
local function learnFromReveal(data)
    if type(data) ~= "table" then return end
    local key = resolvePromptKey(currentMatch.prompt)
    if not key or key == "" then return end

    local rows = data.rows or data.answers or data.players or data.list
    if type(rows) ~= "table" then return end

    local changed = false
    learnedDB[key] = learnedDB[key] or {}

    for _, row in pairs(rows) do
        if type(row) == "table" then
            local w = row.answer or row.word or row.text
            local pts = tonumber(row.pts or row.points or row.score or row.gain or 0) or 0
            local tier = tostring(row.tier or "")
            if type(w) == "string" and w ~= "" and pts > 0 then
                local prev = learnedDB[key][w]
                if not prev or pts > (prev.pts or 0) then
                    learnedDB[key][w] = { pts = pts, tier = tier }
                    changed = true
                end
            end
        end
    end

    if changed then
        saveLearned()
    end
end

table.insert(Controller.Connections, MsgRemote.OnClientEvent:Connect(function(data)
    if not Controller.Running or type(data) ~= "table" then return end
    local t = data.t

    if t == "start" then
        currentMatch.active = true
        currentMatch.round = 0
        currentMatch.rounds = data.rounds or 7
        currentMatch.locked = false
        setStatus("🎮 เริ่มเกมแล้ว (" .. tostring(currentMatch.rounds) .. " รอบ)")
    elseif t == "round" then
        currentMatch.active = true
        currentMatch.round = data.n or (currentMatch.round + 1)
        currentMatch.rounds = data.rounds or currentMatch.rounds
        currentMatch.prompt = data.prompt or ""
        currentMatch.cat = data.cat or ""
        currentMatch.startsAt = data.startsAt or workspace:GetServerTimeNow()
        currentMatch.endsAt = data.endsAt or (currentMatch.startsAt + 25)
        currentMatch.locked = false
        currentMatch.lockedAnswer = nil

        refreshTop5UI()
        setStatus(string.format("📝 รอบ %d/%d: เลือกคำ Top 10 หรือรอ Auto", currentMatch.round, currentMatch.rounds))

        if states.AutoPlay then
            runAutoPlayForRound(currentMatch.round, currentMatch.startsAt)
        end
    elseif t == "locked" then
        local myKey = "u" .. LocalPlayer.UserId
        if data.key == myKey then
            currentMatch.locked = true
        end
    elseif t == "reveal" then
        learnFromReveal(data)
        refreshTop5UI()
    elseif t == "results" or t == "abort" or t == "unseated" then
        currentMatch.active = false
        currentMatch.locked = false
        setStatus("🏁 จบเกมแล้ว")
        if states.AutoJoinBot then
            task.delay(2.0, function()
                if Controller.Running and states.AutoJoinBot and not currentMatch.active then
                    joinBotTable()
                end
            end)
        end
    end
end))

-- Sync if already in an active round when executed
pcall(function()
    local matchGui = LocalPlayer:FindFirstChild("PlayerGui") and LocalPlayer.PlayerGui:FindFirstChild("Match")
    local root = matchGui and matchGui:FindFirstChild("Root")
    local qFrame = root and root:FindFirstChild("Question")
    if qFrame and qFrame.Visible then
        for _, child in ipairs(qFrame:GetDescendants()) do
            if child:IsA("TextLabel") and child.Text ~= "" and not string.find(child.Text, "^รอบ ") then
                if utf8.len(child.Text) and utf8.len(child.Text) > 6 then
                    currentMatch.prompt = child.Text
                    currentMatch.active = true
                    refreshTop5UI()
                    break
                end
            end
        end
    end
end)

refreshTop5UI()
