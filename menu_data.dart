// القائمة الافتراضية (تُستعمل مرة واحدة عند أول تشغيل فقط).
// بعد ذلك تُدار المنتجات من الإعدادات داخل التطبيق.
const rawMenu = '''
Entrées froides|Salade Niçoise|28
Entrées froides|Salade César de Poulet|30
Entrées froides|Salade Mexicaine|30
Entrées froides|Salade de Chef|35
Entrées froides|Salade Riad|35
Entrées froides|Salade Zanzibar|40
Entrées froides|Salade Spécial|45
Entrées froides|Salade Mixte|37
Entrées froides|Salade Royale|60
Plats|Chicken Riad Sauce blanche|42
Plats|Chicken Riad Sauce Champignon|45
Plats|Emincé de poulet sauce champignon|45
Plats|Pollo parmigiana|52
Plats|Escalope de poulet pané|52
Plats|Escalope de poulet sauce moutarde|55
Plats|Cordon bleu|57
Pasticcio|Pasticcio Riad|30
Pasticcio|Pasticcio poulet|37
Pasticcio|Pasticcio viande hachée|37
Pasticcio|Pasticcio mixte|37
Pasticcio|Pasticcio nugget|42
Pasticcio|Pasticcio fruit de mer|48
Burger|Burger Chicken|30
Burger|Burger Américain|30
Burger|Burger Mixe|37
Tacos|Tacos Viande Hachée|32
Tacos|Tacos Poulet|32
Tacos|Tacos Chicken|35
Tacos|Tacos Riad|35
Tacos|Tacos Cordon bleu|35
Sandwich|Sandwich Viande Hachée|28
Sandwich|Sandwich Brochettes Poulet|28
Sandwich|Sandwich Saucisses|28
Sandwich|Sandwich Riad|30
Menus|Menu Speedy|47
Menus|Menu Gourmand|52
Penza|Penza Thon|40
Penza|Penza Mixe|40
Penza|Penza Fermier|40
Penza|Penza Viande Hachée|40
Penza|Penza Fruit de mer|45
Pizzas|Pizza Margherita|25
Pizzas|Pizza Napolitaine|32
Pizzas|Pizza Thon|32
Pizzas|Pizza Marina|37
Pizzas|Pizza Végétarienne|37
Pizzas|Pizza Burger|37
Pizzas|Pizza Dindy|37
Pizzas|Pizza Poulet|40
Pizzas|Pizza 4 Fromages|42
Pizzas|Pizza Fermière|45
Pizzas|Pizza Riad|45
Pizzas|Pizza Fruits de mer|45
Pizzas|Pizza Pepperoni|45
Pizzas|Pizza Parisienne|47
Pizzas|Pizza Royal|47
Pizzas|Pizza Spéciale Maison|50
Pizzas|Pizza Mixte|50
Pâtes|Pâtes Bolognaise|37
Pâtes|Pâtes Carbonara|42
Pâtes|Pâtes Poulet Champignons|42
Pâtes|Pâtes Fruit de mer|47
Pâtes|Supplément Pâtes|15
Pâtes|Supplément Légumes|15
Pâtes|Supplément Riz|15
Pâtes|Supplément Frite|10
Brochett|Brochett Poulet|42
Brochett|Brochett Viande Hachée|45
Brochett|Brochett Mixe Grillé|50
Jus|Jus Orange|18
Jus|Jus Judor|20
Jus|Jus Hawai|20
Jus|Jus Royal|20
Jus|Jus Mangue|20
Jus|Jus Batal|20
Jus|Jus Exotique|20
Jus|Jus Light|20
Jus|Jus Fraise|20
Jus|Jus Papaye|20
Jus|Jus Detox|20
Jus|Jus Samawi|20
Jus|Jus Citron gingembre|20
Jus|Jus Florida|20
Jus|Jus Avocat Kit Kat|22
Jus|Jus Fraiche|22
Jus|Jus Salade Fruits|22
Jus|Jus Avocat Oreo|25
Jus|Jus Avocat Fruit de sec|25
Jus|Jus Zaazaa|35
Boisson|Limonade|10
Boisson|Eau Minéral 1/2|5
Boisson|Eau Minéral 1,5|10
Boisson|Dessert Tiramisu|20
''';
