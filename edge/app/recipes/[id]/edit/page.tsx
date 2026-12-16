'use client';

import { use, useEffect, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import RecipeForm from '@/components/RecipeForm';
import {
  fetchSyncData,
  pushSyncMutation,
  recipeFromFormValues,
  recipeMutation,
  type Recipe,
  type RecipeFormValues,
} from '@/lib/sync';

export default function EditRecipePage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = use(params);
  const router = useRouter();
  const [recipe, setRecipe] = useState<Recipe | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    async function loadRecipe() {
      try {
        const data = await fetchSyncData();
        const found = data.recipes.find(
          (r: Recipe) => r.id === id && !r.deletedAt,
        );
        if (found) {
          setRecipe(found);
        } else {
          setError('Recipe not found in sync data.');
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

  async function handleSubmit(values: RecipeFormValues) {
    if (!recipe) return;
    const now = Date.now();
    const updated = recipeFromFormValues(recipe.id, values, now, recipe);
    await pushSyncMutation(recipeMutation(updated, now), recipe.householdId);
    router.push(`/recipes/${recipe.id}`);
    router.refresh();
  }

  if (loading) {
    return (
      <div className="text-center py-16 text-[#78716C] animate-pulse">
        Loading recipe...
      </div>
    );
  }

  if (error || !recipe) {
    return (
      <div className="max-w-2xl mx-auto py-4 space-y-6">
        <Link
          href="/recipes"
          className="inline-flex items-center gap-2 text-sm font-medium text-[#78716C] hover:text-[#C85A32] transition-colors"
        >
          ← Back to Recipe Box
        </Link>
        <div className="bg-white rounded-3xl border border-[#E8E2D9] p-8 text-center space-y-4">
          <h1 className="text-xl font-serif font-bold text-[#1E1B18]">
            Recipe Not Found
          </h1>
          <p className="text-sm text-[#78716C]">
            {error || 'Could not locate this recipe.'}
          </p>
        </div>
      </div>
    );
  }

  return (
    <div className="max-w-2xl mx-auto py-4 space-y-6">
      <Link
        href={`/recipes/${recipe.id}`}
        className="inline-flex items-center gap-2 text-sm font-medium text-[#78716C] hover:text-[#C85A32] transition-colors"
      >
        ← Back to Recipe
      </Link>

      <RecipeForm
        initial={recipe}
        heading="Edit Recipe"
        submitLabel="Save Changes"
        savingLabel="Saving..."
        onSubmit={handleSubmit}
      />
    </div>
  );
}
