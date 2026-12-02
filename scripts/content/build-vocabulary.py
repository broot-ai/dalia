# Собирает src/data/vocabulary.json из TSV-таблиц. Запуск: python3 scripts/content/build-vocabulary.py
import json, re, unicodedata
HARAKAT = re.compile('[ً-ْٰـ]')
def plain(s): return HARAKAT.sub('', s)
CATS = {
 'greetings':'Приветствия','acquaintance':'Знакомство','family':'Семья','people':'Люди','body':'Части тела',
 'numbers':'Числа','colors':'Цвета','time':'Время','weekdays':'Дни недели','nature':'Природа','weather':'Погода',
 'animals':'Животные','food':'Еда и напитки','home':'Дом','clothes':'Одежда','city':'Город','transport':'Транспорт',
 'education':'Образование','adjectives':'Прилагательные','emotions':'Эмоции','character':'Характер человека',
 'pronouns':'Местоимения','prepositions':'Предлоги','questions':'Вопросительные слова','verbs':'Часто употребляемые глаголы',
 'religion':'Религиозная лексика','quranic':'Кораническая лексика'}
POS = {'n':'существительное','v':'глагол','adj':'прилагательное','pron':'местоимение','prep':'предлог','q':'вопросительное слово','phr':'выражение','num':'числительное','part':'частица','adv':'наречие'}
PRES_TR = 'yaktubu yaqraʾu yadhhabu yajlisu yadkhulu yakhruju yaftaḥu yasmaʿu yashrabu yaʾkulu yaʿlamu yafhamu yadrusu yarjiʿu yanẓuru yaʿmalu yaqūlu yakūnu yanāmu yalʿabu yaṭbukhu'.split()
MAS_TR = 'kitāba qirāʾa dhahāb julūs dukhūl khurūj fatḥ samʿ shurb akl ʿilm fahm dirāsa rujūʿ naẓar ʿamal qawl kawn nawm laʿib ṭabkh'.split()
verbs = {}
rows = [l.rstrip('\n').split('\t') for l in open('scripts/content/verbs.tsv', encoding='utf-8') if l.strip() and not l.startswith('#')]
for i, (past, pres, mas, imp, imptr) in enumerate(rows):
    verbs[past] = {'present': pres, 'presentTr': PRES_TR[i], 'masdar': mas, 'masdarTr': MAS_TR[i], 'imperative': imp, 'imperativeTr': imptr}
words, seen = [], set()
for line in open('scripts/content/vocabulary.tsv', encoding='utf-8'):
    if not line.strip() or line.startswith('#'): continue
    c = line.rstrip('\n').split('\t'); c += [''] * (9 - len(c))
    ar, tr, ru, en, pos, cat, pl, root, g = c
    assert pos in POS, (ar, pos); assert cat in CATS, (ar, cat)
    wid = 'w-' + str(len(words) + 1).zfill(3)
    assert ar not in seen, ar; seen.add(ar)
    w = {'id': wid, 'ar': ar, 'plain': plain(ar), 'tr': tr, 'ru': ru, 'en': en, 'pos': pos, 'cat': cat, 'level': 1, 'status': 'auto-checked'}
    if pl: w['plural'] = pl
    if root: w['root'] = root
    if g: w['gender'] = g
    if pos == 'v': w['verb'] = verbs[ar]
    words.append(w)
assert len(verbs) == sum(1 for w in words if w['pos']=='v')
out = {'version': 1, 'levels': [
  {'id':1,'name':'Начальный','target':300},{'id':2,'name':'Базовый','target':1000},{'id':3,'name':'Средний','target':3000},{'id':4,'name':'Расширенный','target':5000}],
  'categories': CATS, 'pos': POS,
  'note': 'Существительные даны в паузальной форме (без падежного окончания), как они читаются при остановке. Глаголы — в форме прошедшего времени 3-го лица м. р. ед. ч. («он сделал»).',
  'words': words}
json.dump(out, open('src/data/vocabulary.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(len(words), 'words')
