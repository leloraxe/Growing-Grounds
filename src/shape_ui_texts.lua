-- Same culture codes as color_texts.lua. The dotted reference circle uses
-- the resolved radius in metres, independent of the proposed shape.
local function page(title, color, glyph, shape, circle, square, hexagon, octagon, pentagon, triangle,
                    rounded, rectangle, oval, capsule, equal, enclose, inside, rotate, cancel, apply,
                    current, preview, legend, readOnly, failed)
    return {title=title, color=color, glyph=glyph, shape=shape, circle=circle, square=square,
        hexagon=hexagon, octagon=octagon, pentagon=pentagon, triangle=triangle, rounded=rounded,
        rectangle=rectangle, oval=oval, capsule=capsule, equal=equal, enclose=enclose, inside=inside,
        rotate=rotate, left='-15°', right='+15°', cancel=cancel, apply=apply, current=current,
        preview=preview, legend=legend, readOnly=readOnly, failed=failed}
end
local data = {}
data.en = page('Customize Base','Color','Glyph','Shape',
    'Circle','Square','Hexagon','Octagon','Pentagon','Triangle','Rounded','Rectangle','Oval','Capsule',
    'Same area','Enclose circle','Fit inside','Rotation','Cancel','Apply',
    'Current','Preview','Dots mark the original circle (%.1f m radius)','View only','Could not change the shape')
data.fr = page('Personnaliser la base','Couleur','Glyphe','Forme',
    'Cercle','Carré','Hexagone','Octogone','Pentagone','Triangle','Carré arrondi','Rectangle','Ovale','Capsule',
    'Même aire','Englober le cercle','Dans le cercle','Rotation','Annuler','Appliquer',
    'Actuelle','Aperçu','Cercle en pointillé (rayon de %.1f m)','Consultation seule','Impossible de modifier la forme')
data.de = page('Lager anpassen','Farbe','Glyphe','Form',
    'Kreis','Quadrat','Sechseck','Achteck','Fünfeck','Dreieck','Abgerundet','Rechteck','Oval','Kapsel',
    'Gleiche Fläche','Kreis umschließen','Im Kreis','Drehung','Abbrechen','Anwenden',
    'Aktuell','Vorschau','Gepunkteter Kreis (Radius %.1f m)','Nur Ansicht','Form konnte nicht geändert werden')
data.es = page('Personalizar la base','Color','Glifo','Forma',
    'Círculo','Cuadrado','Hexágono','Octágono','Pentágono','Triángulo','Redondeado','Rectángulo','Óvalo','Cápsula',
    'Misma área','Rodear el círculo','Dentro del círculo','Rotación','Cancelar','Aplicar',
    'Actual','Vista previa','Círculo punteado (radio de %.1f m)','Solo lectura','No se pudo cambiar la forma')
data['es-MX'] = data.es
data.it = page('Personalizza la base','Colore','Glifo','Forma',
    'Cerchio','Quadrato','Esagono','Ottagono','Pentagono','Triangolo','Arrotondato','Rettangolo','Ovale','Capsula',
    'Stessa area','Intorno al cerchio','Nel cerchio','Rotazione','Annulla','Applica',
    'Attuale','Anteprima','Cerchio tratteggiato (raggio di %.1f m)','Sola lettura','Impossibile cambiare la forma')
data['pt-BR'] = page('Personalizar base','Cor','Glifo','Forma',
    'Círculo','Quadrado','Hexágono','Octógono','Pentágono','Triângulo','Arredondado','Retângulo','Oval','Cápsula',
    'Mesma área','Envolver círculo','Dentro do círculo','Rotação','Cancelar','Aplicar',
    'Atual','Prévia','Círculo pontilhado (raio de %.1f m)','Apenas visualização','Não foi possível alterar a forma')
data.pl = page('Dostosuj bazę','Kolor','Glif','Kształt',
    'Koło','Kwadrat','Sześciokąt','Ośmiokąt','Pięciokąt','Trójkąt','Zaokrąglony','Prostokąt','Owal','Kapsuła',
    'To samo pole','Wokół koła','W kole','Obrót','Anuluj','Zastosuj',
    'Obecny','Podgląd','Koło z kropek (promień %.1f m)','Tylko podgląd','Nie można zmienić kształtu')
data.ru = page('Настроить базу','Цвет','Глиф','Форма',
    'Круг','Квадрат','Шестиугольник','Восьмиугольник','Пятиугольник','Треугольник','Скруглённый','Прямоугольник','Овал','Капсула',
    'Та же площадь','Вокруг круга','Внутри круга','Поворот','Отмена','Применить',
    'Сейчас','Просмотр','Пунктирный круг (радиус %.1f м)','Только просмотр','Не удалось изменить форму')
data.tr = page('Üssü özelleştir','Renk','Sembol','Şekil',
    'Daire','Kare','Altıgen','Sekizgen','Beşgen','Üçgen','Yuvarlatılmış','Dikdörtgen','Oval','Kapsül',
    'Aynı alan','Daireyi çevrele','Daireye sığdır','Döndür','İptal','Uygula',
    'Mevcut','Önizleme','Noktalı daire (yarıçap %.1f m)','Salt okunur','Şekil değiştirilemedi')
data.id = page('Sesuaikan markas','Warna','Glif','Bentuk',
    'Lingkaran','Persegi','Segi enam','Segi delapan','Segi lima','Segitiga','Sudut bulat','Persegi panjang','Oval','Kapsul',
    'Luas sama','Kelilingi lingkaran','Di dalam lingkaran','Rotasi','Batal','Terapkan',
    'Saat ini','Pratinjau','Lingkaran bertitik (radius %.1f m)','Hanya lihat','Bentuk tidak dapat diubah')
data.vi = page('Tùy chỉnh căn cứ','Màu','Ký hiệu','Hình dạng',
    'Tròn','Vuông','Lục giác','Bát giác','Ngũ giác','Tam giác','Bo góc','Chữ nhật','Bầu dục','Viên nang',
    'Cùng diện tích','Bao quanh tròn','Trong hình tròn','Xoay','Hủy','Áp dụng',
    'Hiện tại','Xem trước','Vòng tròn nét chấm (bán kính %.1f m)','Chỉ xem','Không thể đổi hình dạng')
data.th = page('ปรับแต่งฐาน','สี','สัญลักษณ์','รูปทรง',
    'วงกลม','จัตุรัส','หกเหลี่ยม','แปดเหลี่ยม','ห้าเหลี่ยม','สามเหลี่ยม','มุมมน','ผืนผ้า','วงรี','แคปซูล',
    'พื้นที่เท่ากัน','ล้อมวงกลม','ในวงกลม','หมุน','ยกเลิก','ใช้',
    'ปัจจุบัน','ตัวอย่าง','วงกลมเส้นประ (รัศมี %.1f ม.)','ดูเท่านั้น','เปลี่ยนรูปทรงไม่ได้')
data.ja = page('拠点をカスタマイズ','カラー','グリフ','形状',
    '円','正方形','六角形','八角形','五角形','三角形','角丸','長方形','楕円','カプセル',
    '同じ面積','円を囲む','円の内側','回転','キャンセル','適用',
    '現在','プレビュー','点線は元の円（半径 %.1f m）','閲覧のみ','形状を変更できません')
data.ko = page('거점 꾸미기','색상','문양','모양',
    '원','정사각형','육각형','팔각형','오각형','삼각형','둥근 사각형','직사각형','타원','캡슐',
    '같은 면적','원 둘러싸기','원 안에 맞춤','회전','취소','적용',
    '현재','미리 보기','점선은 원래 원을 표시합니다 (반경 %.1f m)','보기 전용','모양을 변경할 수 없습니다')
data['zh-Hans'] = page('自定义据点','颜色','徽记','形状',
    '圆形','正方形','六边形','八边形','五边形','三角形','圆角方形','长方形','椭圆形','胶囊形',
    '相同面积','包围圆形','圆形内侧','旋转','取消','应用',
    '当前','预览','虚线表示原始圆形（半径 %.1f 米）','仅查看','无法更改形状')
data['zh-Hant'] = page('自訂據點','顏色','徽記','形狀',
    '圓形','正方形','六邊形','八邊形','五邊形','三角形','圓角方形','長方形','橢圓形','膠囊形',
    '相同面積','包圍圓形','圓形內側','旋轉','取消','套用',
    '目前','預覽','虛線表示原始圓形（半徑 %.1f 公尺）','僅供查看','無法變更形狀')
-- The host chooses defaults in Mod Settings. The two Spanish locales
-- share a dictionary and the Palbox and host panel share choice labels.
local function host(t, title, enabled, default, perBase, sizing)
    t.modsShapesTitle, t.modsShapes, t.modsShapeDefault = title, enabled, default
    t.modsShapePerBase, t.modsShapeSizing = perBase, sizing
end
host(data.en, 'Base shapes (experimental, restart required)', 'Enable base shapes', 'Default shape', 'Allow changes at each Palbox', 'Default sizing')
host(data.fr, 'Formes des bases (expérimental, redémarrage requis)', 'Activer les formes de base', 'Forme par défaut', 'Autoriser les changements à chaque Boîte à Pals', 'Dimensionnement par défaut')
host(data.de, 'Lagerformen (experimentell, Neustart erforderlich)', 'Lagerformen aktivieren', 'Standardform', 'Änderungen an jeder Pal-Box erlauben', 'Standardgröße')
host(data.es, 'Formas de base (experimental, requiere reiniciar)', 'Activar formas de base', 'Forma predeterminada', 'Permitir cambios en cada caja Pal', 'Tamaño predeterminado')
host(data.it, 'Forme delle basi (sperimentale, riavvio richiesto)', 'Attiva le forme delle basi', 'Forma predefinita', 'Consenti modifiche in ogni base', 'Dimensioni predefinite')
host(data['pt-BR'], 'Formas de base (experimental, requer reinício)', 'Ativar formas de base', 'Forma padrão', 'Permitir alterações em cada base', 'Tamanho padrão')
host(data.pl, 'Kształty baz (eksperymentalne, wymagany restart)', 'Włącz kształty baz', 'Domyślny kształt', 'Pozwól na zmiany w każdej bazie', 'Domyślny rozmiar')
host(data.ru, 'Формы баз (эксперимент, нужен перезапуск)', 'Включить формы баз', 'Форма по умолчанию', 'Разрешить изменения на каждой базе', 'Размер по умолчанию')
host(data.tr, 'Üs şekilleri (deneysel, yeniden başlatma gerekir)', 'Üs şekillerini etkinleştir', 'Varsayılan şekil', 'Her üste değişikliklere izin ver', 'Varsayılan boyut')
host(data.id, 'Bentuk markas (eksperimental, perlu mulai ulang)', 'Aktifkan bentuk markas', 'Bentuk bawaan', 'Izinkan perubahan di tiap markas', 'Ukuran bawaan')
host(data.vi, 'Hình dạng căn cứ (thử nghiệm, cần khởi động lại)', 'Bật hình dạng căn cứ', 'Hình dạng mặc định', 'Cho phép thay đổi ở từng căn cứ', 'Kích thước mặc định')
host(data.th, 'รูปทรงฐาน (ทดลอง ต้องเริ่มเกมใหม่)', 'เปิดใช้รูปทรงฐาน', 'รูปทรงเริ่มต้น', 'อนุญาตให้เปลี่ยนแยกตามฐาน', 'ขนาดเริ่มต้น')
host(data.ja, '拠点の形状（試験機能・再起動が必要）', '拠点の形状を有効化', '標準の形状', '拠点ごとの変更を許可', '標準のサイズ')
host(data.ko, '거점 모양 (실험 기능, 재시작 필요)', '거점 모양 사용', '기본 모양', '거점별 변경 허용', '기본 크기')
host(data['zh-Hans'], '据点形状（实验功能，需重启）', '启用据点形状', '默认形状', '允许各据点单独更改', '默认大小')
host(data['zh-Hant'], '據點形狀（實驗功能，需重新啟動）', '啟用據點形狀', '預設形狀', '允許各據點單獨變更', '預設大小')
local function payment(t, label, price, shortfall, free, unavailable)
    t.modsShapePrice, t.price, t.shortfall = label, price, shortfall
    t.free, t.unavailable = free, unavailable
end
payment(data.en, 'Shape change price', '%d Gold Coins', 'Need %d more Gold Coins', 'Free', 'Inventory unavailable')
payment(data.fr, 'Prix du changement de forme', '%d pièces d’or', 'Il manque %d pièces d’or', 'Gratuit', 'Inventaire indisponible')
payment(data.de, 'Preis für Formänderung', '%d Goldmünzen', 'Es fehlen %d Goldmünzen', 'Kostenlos', 'Inventar nicht verfügbar')
payment(data.es, 'Precio del cambio de forma', '%d monedas de oro', 'Faltan %d monedas de oro', 'Gratis', 'Inventario no disponible')
payment(data.it, 'Prezzo del cambio di forma', '%d monete d’oro', 'Mancano %d monete d’oro', 'Gratis', 'Inventario non disponibile')
payment(data['pt-BR'], 'Preço da mudança de forma', '%d moedas de ouro', 'Faltam %d moedas de ouro', 'Grátis', 'Inventário indisponível')
payment(data.pl, 'Cena zmiany kształtu', 'Złote monety: %d', 'Brakujące złote monety: %d', 'Bezpłatnie', 'Ekwipunek niedostępny')
payment(data.ru, 'Цена изменения формы', 'Золотые монеты: %d', 'Не хватает золотых монет: %d', 'Бесплатно', 'Инвентарь недоступен')
payment(data.tr, 'Şekil değiştirme ücreti', '%d altın sikke', '%d altın sikke eksik', 'Ücretsiz', 'Envantere erişilemiyor')
payment(data.id, 'Biaya ubah bentuk', '%d koin emas', 'Perlu %d koin emas lagi', 'Gratis', 'Inventaris tidak tersedia')
payment(data.vi, 'Phí đổi hình dạng', '%d xu vàng', 'Cần thêm %d xu vàng', 'Miễn phí', 'Không thể mở túi đồ')
payment(data.th, 'ค่าเปลี่ยนรูปทรง', '%d เหรียญทอง', 'ขาดอีก %d เหรียญทอง', 'ฟรี', 'ไม่สามารถเข้าถึงช่องเก็บของ')
payment(data.ja, '形状変更の費用', '金貨%d枚', '金貨があと%d枚必要です', '無料', '所持品を確認できません')
payment(data.ko, '모양 변경 비용', '금화 %d개', '금화 %d개가 더 필요합니다', '무료', '인벤토리를 확인할 수 없습니다')
payment(data['zh-Hans'], '形状更改费用', '%d 枚金币', '还差 %d 枚金币', '免费', '无法读取背包')
payment(data['zh-Hant'], '形狀變更費用', '%d 枚金幣', '還差 %d 枚金幣', '免費', '無法讀取背包')
return {get = function(culture) return data[culture] or data.en end}
