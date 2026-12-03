"""Schreibt art/jobs.json: Name, Vorlage und Prompt für jede Tier-Form."""
import json, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from shapes import all_shapes, ROOT

ANIMAL = {
    "katze": ("grey tabby cat", "Soft grey fur with darker tabby stripes, pink inner ears, small ears, tail curled tightly along its own body."),
    "fuchs": ("orange fox", "Orange fur, cream-white cheeks and belly, small ears with dark tips, fluffy white-tipped tail tucked tightly against its body."),
    "hase": ("cream-white bunny", "Cream-white fur, long ears laid back flat along its own back, pink inner ears, round fluffy tail."),
    "frosch": ("light green frog", "Light green skin with a few lighter spots, two round eye bumps with closed eyes, wide gentle smile, little webbed feet tucked in."),
    "igel": ("hedgehog", "Beige face and belly, back covered in soft rounded brown spines, tiny round ears, small black nose."),
    "panda": ("panda", "White fluffy body with small black ears, black eye patches, black arms and legs tucked against its white belly; the body is mostly white."),
    "dackel": ("brown dachshund puppy", "Warm brown short fur, long floppy darker ears hanging down beside the face, lighter muzzle, black nose, short legs tucked under, thin short tail."),
    "schwein": ("pink piglet", "Soft pink skin, round snout with two nostrils, small folded ears, curly tail lying on its body."),
    "pinguin": ("navy-blue baby penguin", "Navy-blue back and flippers, white face and belly, small orange beak and orange feet, flippers hugging its sides."),
    "kueken": ("fluffy yellow chick", "Fluffy yellow down, tiny orange beak, small wings tucked in, tiny tuft of feathers on the head."),
}
PROMPT = ("Repaint this flat placeholder as one adorable chubby sleeping {animal}, seen from above, in the same soft hand-painted style as the style image. "
    "The animal's own body is stretched, bent or curled so that it fills the entire placeholder silhouette edge to edge: same outline, same size, same position, head where the placeholder face is, face upright. "
    "Everything (ears, paws, tail) stays INSIDE the placeholder silhouette, nothing sticks out beyond it. "
    "The silhouette is the animal itself: no cushion, no blanket, no mat, no dark backing shape behind it, no drop shadow, no glow, no halo. "
    "{details} Closed happy eyes, rosy cheeks, thick soft dark-brown outline around the whole body. Plain pure white background, nothing else in the image.")

jobs = [{"name": n, "template": f"art/templates/{n}.png", "out": f"art/raw/{n}.png",
         "prompt": PROMPT.format(animal=ANIMAL[s["sp"]][0], details=ANIMAL[s["sp"]][1])}
        for n, s in sorted(all_shapes().items())]
(ROOT / "art/jobs.json").write_text(json.dumps(jobs, indent=1))
print(len(jobs))
