'use client';

import { useState } from 'react';
import Link from 'next/link';
import type { Recipe, RecipeFormValues } from '@/lib/sync';

function linesOf(json: string | undefined): string {
  if (!json) return '';
  try {
    const parsed = JSON.parse(json);
    if (Array.isArray(parsed)) {
      return parsed.map((entry) => String(entry)).join('\n');
    }
  } catch {
    // Stored value is not a JSON array; show it raw.
  }
  return json;
}

function splitLines(text: string): string[] {
  return text
    .split('\n')
    .map((line) => line.trim())
    .filter(Boolean);
}

const inputClass =
  'w-full px-4 py-2.5 rounded-xl border border-[#E8E2D9] focus:outline-none focus:ring-2 focus:ring-[#C85A32] bg-[#FAF7F2]';
const labelClass =
  'block text-xs font-semibold text-[#78716C] mb-1 uppercase tracking-wider';

/**
 * Create/edit recipe form shared by `/recipes/new` and
 * `/recipes/[id]/edit`. Submits plain field values; the page owns IDs,
 * timestamps, and the sync mutation.
 */
export default function RecipeForm({
  initial,
  heading,
  submitLabel,
  savingLabel,
  onSubmit,
}: {
  initial?: Recipe | null;
  heading: string;
  submitLabel: string;
  savingLabel: string;
  onSubmit: (values: RecipeFormValues) => Promise<void>;
}) {
  const [title, setTitle] = useState(initial?.title ?? '');
  const [servings, setServings] = useState(initial?.servings ?? 4);
  const [prepTime, setPrepTime] = useState(initial?.prepTimeMinutes ?? 15);
  const [cookTime, setCookTime] = useState(initial?.cookTimeMinutes ?? 30);
  const [ingredients, setIngredients] = useState(linesOf(initial?.ingredientsJson));
  const [instructions, setInstructions] = useState(
    linesOf(initial?.instructionsJson),
  );
  const [notes, setNotes] = useState(initial?.notes ?? '');
  const [sourceUrl, setSourceUrl] = useState(initial?.sourceUrl ?? '');
  const [rating, setRating] = useState(initial?.rating ?? 0);
  const [isFavorite, setIsFavorite] = useState(initial?.isFavorite ?? false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!title.trim()) return;
    setLoading(true);
    setError(null);
    try {
      await onSubmit({
        title: title.trim(),
        servings,
        prepTimeMinutes: prepTime,
        cookTimeMinutes: cookTime,
        ingredients: splitLines(ingredients),
        instructions: splitLines(instructions),
        notes: notes.trim() || null,
        sourceUrl: sourceUrl.trim() || null,
        rating,
        isFavorite,
      });
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to save recipe');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="bg-white rounded-3xl border border-[#E8E2D9] p-8 shadow-sm">
      <h1 className="text-2xl font-serif font-bold text-[#1E1B18] mb-6">
        {heading}
      </h1>

      {error && (
        <div className="mb-4 p-3 rounded-xl bg-red-50 text-red-700 text-sm font-medium border border-red-200">
          {error}
        </div>
      )}

      <form onSubmit={handleSubmit} className="space-y-5">
        <div>
          <label className={labelClass} htmlFor="recipe-title">
            Recipe Title
          </label>
          <input
            id="recipe-title"
            type="text"
            required
            value={title}
            onChange={(e) => setTitle(e.target.value)}
            placeholder="e.g. Tuscan Garlic Pasta"
            className={inputClass}
          />
        </div>

        <div className="grid grid-cols-2 sm:grid-cols-4 gap-4">
          <div>
            <label className={labelClass} htmlFor="recipe-prep">
              Prep Time (mins)
            </label>
            <input
              id="recipe-prep"
              type="number"
              min={0}
              value={prepTime}
              onChange={(e) => setPrepTime(Number(e.target.value))}
              className={inputClass}
            />
          </div>
          <div>
            <label className={labelClass} htmlFor="recipe-cook">
              Cook Time (mins)
            </label>
            <input
              id="recipe-cook"
              type="number"
              min={0}
              value={cookTime}
              onChange={(e) => setCookTime(Number(e.target.value))}
              className={inputClass}
            />
          </div>
          <div>
            <label className={labelClass} htmlFor="recipe-servings">
              Servings
            </label>
            <input
              id="recipe-servings"
              type="number"
              min={1}
              value={servings}
              onChange={(e) => setServings(Number(e.target.value))}
              className={inputClass}
            />
          </div>
          <div>
            <label className={labelClass} htmlFor="recipe-rating">
              Rating
            </label>
            <select
              id="recipe-rating"
              value={rating}
              onChange={(e) => setRating(Number(e.target.value))}
              className={inputClass}
            >
              <option value={0}>Unrated</option>
              {[1, 2, 3, 4, 5].map((value) => (
                <option key={value} value={value}>
                  {'★'.repeat(value)}
                </option>
              ))}
            </select>
          </div>
        </div>

        <div>
          <label className={labelClass} htmlFor="recipe-ingredients">
            Ingredients (one per line)
          </label>
          <textarea
            id="recipe-ingredients"
            rows={5}
            value={ingredients}
            onChange={(e) => setIngredients(e.target.value)}
            placeholder={'1 lb pasta\n3 cloves garlic, minced\n1/2 cup heavy cream'}
            className={`${inputClass} font-mono text-sm`}
          />
        </div>

        <div>
          <label className={labelClass} htmlFor="recipe-instructions">
            Instructions (one step per line)
          </label>
          <textarea
            id="recipe-instructions"
            rows={5}
            value={instructions}
            onChange={(e) => setInstructions(e.target.value)}
            placeholder={
              'Boil pasta in salted water.\nSaute garlic in olive oil.\nStir in cream and toss pasta.'
            }
            className={`${inputClass} font-mono text-sm`}
          />
        </div>

        <div>
          <label className={labelClass} htmlFor="recipe-notes">
            Notes
          </label>
          <textarea
            id="recipe-notes"
            rows={2}
            value={notes}
            onChange={(e) => setNotes(e.target.value)}
            placeholder="Optional tips, variations, or source details"
            className={`${inputClass} text-sm`}
          />
        </div>

        <div>
          <label className={labelClass} htmlFor="recipe-source">
            Source URL
          </label>
          <input
            id="recipe-source"
            type="url"
            value={sourceUrl}
            onChange={(e) => setSourceUrl(e.target.value)}
            placeholder="https://example.com/recipe"
            className={inputClass}
          />
        </div>

        <div className="flex items-center gap-3">
          <input
            type="checkbox"
            id="recipe-favorite"
            checked={isFavorite}
            onChange={(e) => setIsFavorite(e.target.checked)}
            className="w-4 h-4 text-[#C85A32] rounded focus:ring-[#C85A32]"
          />
          <label
            htmlFor="recipe-favorite"
            className="text-sm font-medium text-[#1E1B18] cursor-pointer"
          >
            Mark as Favorite Recipe
          </label>
        </div>

        <div className="pt-4 flex gap-4">
          <button
            type="submit"
            disabled={loading}
            className="flex-1 py-3 rounded-xl bg-[#C85A32] text-white font-semibold hover:bg-[#b04d27] transition-colors disabled:opacity-50 shadow-sm cursor-pointer"
          >
            {loading ? savingLabel : submitLabel}
          </button>
          <Link
            href="/recipes"
            className="px-6 py-3 rounded-xl border border-[#E8E2D9] hover:bg-[#FAF7F2] text-sm font-medium transition-colors"
          >
            Cancel
          </Link>
        </div>
      </form>
    </div>
  );
}
