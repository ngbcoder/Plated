'use client';

import { useEffect, useState, use } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import {
  fetchSyncData,
  pushSyncMutation,
  recipeMutation,
  type Recipe,
} from '@/lib/sync';

/**
 * Section heading carried in instruction lines (`## Prep the meat`, or
 * legacy `--- Prep the meat ---` from older imports): returns the
 * heading text, '' for a bare separator, or null for a real step.
 */
function sectionHeadingOf(line: string): string | null {
  const trimmed = line.trim();
  if (/^[-=*_]{2,}$/.test(trimmed)) return '';
  const markdown = trimmed.match(/^#{1,6}\s+(.+?)\s*#*\s*$/);
  if (markdown) return markdown[1].replace(/[:\s]+$/, '');
  const dashed = trimmed.match(/^-{2,}\s*(.+?)\s*-{2,}$/);
  if (dashed && dashed[1].length <= 80) {
    return dashed[1].replace(/[:\s]+$/, '');
  }
  return null;
}

export default function RecipeDetailPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = use(params);
  const router = useRouter();
  const [recipe, setRecipe] = useState<Recipe | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [deleting, setDeleting] = useState(false);
  const [deleteError, setDeleteError] = useState<string | null>(null);

  useEffect(() => {
    async function loadRecipe() {
      try {
        const data = await fetchSyncData();
        if (data && Array.isArray(data.recipes)) {
          const found = data.recipes.find(
            (r: Recipe) => r.id === id && !r.deletedAt,
          );
          if (found) {
            setRecipe(found);
          } else {
            setError('Recipe not found in sync data.');
          }
        }
      } catch (err) {
        setError(
          err instanceof Error ? err.message : 'Failed to load recipe',
        );
      } finally {
        setLoading(false);
      }
    }
    loadRecipe();
  }, [id]);

  async function handleDelete() {
    if (!recipe) return;
    if (
      !window.confirm(
        `Delete "${recipe.title}"? This removes it from your Recipe Box on all devices.`,
      )
    ) {
      return;
    }
    setDeleting(true);
    setDeleteError(null);
    try {
      const now = Date.now();
      const tombstone: Recipe = {
        ...recipe,
        deletedAt: now,
        updatedAt: now,
      };
      await pushSyncMutation(
        recipeMutation(tombstone, now),
        recipe.householdId,
      );
      router.push('/recipes');
      router.refresh();
    } catch (err) {
      setDeleteError(
        err instanceof Error ? err.message : 'Failed to delete recipe',
      );
      setDeleting(false);
    }
  }

  if (loading) {
    return (
      <div className="text-center py-16 text-[#78716C] animate-pulse">
        Loading recipe details...
      </div>
    );
  }

  if (error || !recipe) {
    return (
      <div className="max-w-2xl mx-auto py-12 text-center">
        <div className="bg-white rounded-3xl border border-[#E8E2D9] p-8 space-y-4">
          <h2 className="text-xl font-serif font-bold text-[#1E1B18]">
            Recipe Not Found
          </h2>
          <p className="text-sm text-[#78716C]">{error || 'Could not locate this recipe.'}</p>
          <Link
            href="/recipes"
            className="inline-block px-5 py-2.5 rounded-full bg-[#C85A32] text-white text-sm font-medium"
          >
            ← Back to Recipe Box
          </Link>
        </div>
      </div>
    );
  }

  let ingredients: string[] = [];
  let instructions: string[] = [];
  try {
    const parsedIng = JSON.parse(recipe.ingredientsJson);
    if (Array.isArray(parsedIng)) ingredients = parsedIng;
  } catch (_) {}
  try {
    const parsedInst = JSON.parse(recipe.instructionsJson);
    if (Array.isArray(parsedInst)) instructions = parsedInst;
  } catch (_) {}

  return (
    <div className="max-w-3xl mx-auto space-y-8 py-4">
      <Link
        href="/recipes"
        className="inline-flex items-center gap-2 text-sm font-medium text-[#78716C] hover:text-[#C85A32] transition-colors"
      >
        ← Back to Recipe Box
      </Link>

      <div className="bg-white rounded-3xl border border-[#E8E2D9] p-8 shadow-sm space-y-6">
        <div className="flex items-start justify-between gap-4">
          <div>
            <h1 className="text-3xl font-serif font-bold text-[#1E1B18] mb-2">
              {recipe.title}
            </h1>
            <p className="text-sm text-[#78716C]">
              {recipe.notes || 'No description notes provided.'}
            </p>
          </div>
          {recipe.isFavorite && (
            <span className="text-red-500 font-bold text-2xl">♥</span>
          )}
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <Link
            href={`/recipes/${recipe.id}/edit`}
            className="px-4 py-2 rounded-full bg-[#C85A32] text-white text-sm font-medium hover:bg-[#b04d27] transition-colors"
          >
            Edit Recipe
          </Link>
          <button
            type="button"
            onClick={handleDelete}
            disabled={deleting}
            className="px-4 py-2 rounded-full border border-red-200 text-red-700 text-sm font-medium hover:bg-red-50 transition-colors disabled:opacity-50 cursor-pointer"
          >
            {deleting ? 'Deleting...' : 'Delete Recipe'}
          </button>
          {deleteError && (
            <span className="text-sm text-red-700 font-medium">
              {deleteError}
            </span>
          )}
        </div>

        <div className="grid grid-cols-3 gap-4 py-4 border-y border-[#F2EDE4] text-center">
          <div>
            <div className="text-xs uppercase font-semibold text-[#78716C]">Prep Time</div>
            <div className="text-lg font-bold text-[#1E1B18]">{recipe.prepTimeMinutes}m</div>
          </div>
          <div>
            <div className="text-xs uppercase font-semibold text-[#78716C]">Cook Time</div>
            <div className="text-lg font-bold text-[#1E1B18]">{recipe.cookTimeMinutes}m</div>
          </div>
          <div>
            <div className="text-xs uppercase font-semibold text-[#78716C]">Servings</div>
            <div className="text-lg font-bold text-[#1E1B18]">{recipe.servings}</div>
          </div>
        </div>

        {ingredients.length > 0 && (
          <div className="space-y-3">
            <h2 className="text-xl font-serif font-bold text-[#1E1B18]">
              Ingredients
            </h2>
            <ul className="space-y-2">
              {ingredients.map((ing, i) => (
                <li key={i} className="flex items-center gap-3 text-sm text-[#1E1B18]">
                  <span className="w-2 h-2 rounded-full bg-[#C85A32]" />
                  <span>{ing}</span>
                </li>
              ))}
            </ul>
          </div>
        )}

        {instructions.length > 0 && (
          <div className="space-y-4 pt-4 border-t border-[#F2EDE4]">
            <h2 className="text-xl font-serif font-bold text-[#1E1B18]">
              Instructions
            </h2>
            <ol className="space-y-4">
              {instructions.map((step, i) => {
                const heading = sectionHeadingOf(step);
                if (heading !== null) {
                  if (heading === '') return null;
                  return (
                    <li
                      key={i}
                      className="pt-2 text-base font-serif font-bold text-[#C85A32]"
                    >
                      {heading}
                    </li>
                  );
                }
                const stepNumber =
                  instructions
                    .slice(0, i + 1)
                    .filter((line) => sectionHeadingOf(line) === null)
                    .length;
                return (
                  <li key={i} className="flex gap-4 text-sm text-[#1E1B18]">
                    <span className="w-6 h-6 rounded-full bg-[#FAF7F2] border border-[#E8E2D9] flex items-center justify-center font-bold text-xs shrink-0 text-[#C85A32]">
                      {stepNumber}
                    </span>
                    <p className="pt-0.5 leading-relaxed">{step}</p>
                  </li>
                );
              })}
            </ol>
          </div>
        )}
      </div>
    </div>
  );
}
