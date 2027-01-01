-- Product-level moderation: seller submissions remain private until admin approval.
-- Apply only to a development Supabase branch first; do not run on production yet.

DROP POLICY IF EXISTS "Verified seller accounts can add products" ON public.products;
CREATE POLICY "Verified sellers submit products for review"
ON public.products
FOR INSERT
TO authenticated
WITH CHECK (
  seller_id = (SELECT auth.uid())
  AND status = 'pending'
  AND private.marketplace_account_is_active()
  AND EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.account_type = 'seller'
      AND p.is_verified = true
  )
);

-- Sellers may edit their own listings, but cannot publish them themselves.
-- Publication remains an administrator-only operation through admin_moderate_product().
CREATE OR REPLACE FUNCTION private.prevent_seller_self_publishing_product()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
  IF auth.uid() = OLD.seller_id
     AND OLD.status IS DISTINCT FROM NEW.status
     AND NEW.status = 'active' THEN
    RAISE EXCEPTION 'Only MarketHub administrators can approve and publish products';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS prevent_seller_self_publishing_product ON public.products;
CREATE TRIGGER prevent_seller_self_publishing_product
BEFORE UPDATE OF status ON public.products
FOR EACH ROW
EXECUTE FUNCTION private.prevent_seller_self_publishing_product();

COMMENT ON FUNCTION private.prevent_seller_self_publishing_product()
IS 'Prevents a seller from changing a product status to active; administrators publish through admin_moderate_product.';
