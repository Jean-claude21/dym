"""Une carte s'affiche-t-elle vraiment ? Contrôle fait sur l'image, pas sur le texte."""
from collections import Counter

PINS = {'boutique': None, 'livreur': (0xF6, 0xC3, 0x43)}


def crop(phone, box, name):
    image = phone.d.screenshot().convert('RGB').crop(tuple(box))
    image.save(f'essai/carte_{name}_{phone.who}.png')
    return image


def drawn(image):
    """Fond tracé : assez de couleurs, et aucune qui remplit presque tout."""
    small = image.resize((160, max(1, 160 * image.height // image.width)))
    colors = Counter((r // 8, g // 8, b // 8) for r, g, b in small.getdata())
    share = colors.most_common(1)[0][1] / (small.width * small.height)
    return len(colors) >= 25 and share < 0.93, f'{len(colors)} teintes, fond {share:.0%}'


def spot(image, rgb, tolerance=14):
    """Centre d'une épingle de cette couleur, ou None."""
    px = image.load()
    hits = [(x, y) for y in range(0, image.height, 2) for x in range(0, image.width, 2)
            if all(abs(a - b) <= tolerance for a, b in zip(px[x, y], rgb))]
    if len(hits) < 40:
        return None
    return sum(x for x, _ in hits) // len(hits), sum(y for _, y in hits) // len(hits)


def marks(image, rgb=(0x2B, 0x2B, 0x2B), tolerance=22):
    """Épingles de boutiques : amas de pixels sombres, du plus gros au plus petit."""
    px, cells = image.load(), Counter()
    for y in range(0, image.height, 2):
        for x in range(0, image.width, 2):
            if all(abs(a - b) <= tolerance for a, b in zip(px[x, y], rgb)):
                cells[x // 60, y // 60] += 1
    return [(cx * 60 + 30, cy * 60 + 30) for (cx, cy), n in cells.most_common(8) if n > 60]


def route_drawn(image, green=(0x14, 0x5C, 0x43)):
    """Un trait vert continu : la couleur de l'itinéraire sur assez de lignes."""
    px = image.load()
    rows = sum(1 for y in range(0, image.height, 2) if any(
        all(abs(a - b) <= 24 for a, b in zip(px[x, y], green)) for x in range(0, image.width, 2)))
    return rows / (image.height / 2)
