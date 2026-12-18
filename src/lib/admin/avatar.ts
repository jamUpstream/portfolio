import { z } from "zod";

const style = z.int().min(0).max(2);
const accessory = z.int().min(0).max(1);
const tone = z.int().min(0).max(5);
const color = z.int().min(0).max(7);

export const avatarSchema = z.strictObject({
  hair: style, hat: style, top: style,
  glasses: accessory, bag: accessory,
  skin: tone, hairColor: tone,
  hatColor: color, shirt: color, pants: color, shoes: color,
});
