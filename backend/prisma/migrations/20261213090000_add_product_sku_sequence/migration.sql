BEGIN;

-- Prevent concurrent product writes while the existing rows are assigned SKUs.
LOCK TABLE public."Product" IN ACCESS EXCLUSIVE MODE;

CREATE SEQUENCE public.product_sku_seq
    AS BIGINT
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER TABLE public."Product"
    ADD COLUMN "sku" TEXT;

-- Preserve the reviewed ordering: oldest product first, then stable product ID.
WITH numbered_products AS (
    SELECT
        "id",
        ROW_NUMBER() OVER (ORDER BY "createdAt" ASC, "id" ASC) AS sequence_number
    FROM public."Product"
)
UPDATE public."Product" AS product
SET "sku" = 'SKU-SKS-' || LPAD(numbered_products.sequence_number::TEXT, GREATEST(3, LENGTH(numbered_products.sequence_number::TEXT)), '0')
FROM numbered_products
WHERE product."id" = numbered_products."id";

-- The next generated value is one greater than the number assigned above.
SELECT setval(
    'public.product_sku_seq'::regclass,
    GREATEST(COUNT(*), 1),
    COUNT(*) > 0
)
FROM public."Product";

-- Generate one sequence value per product and retain all digits above 999.
CREATE OR REPLACE FUNCTION public.next_product_sku()
RETURNS TEXT
LANGUAGE plpgsql
AS $sku$
DECLARE
    sequence_value BIGINT;
BEGIN
    sequence_value := nextval('public.product_sku_seq'::regclass);
    RETURN 'SKU-SKS-' || LPAD(
        sequence_value::TEXT,
        GREATEST(3, LENGTH(sequence_value::TEXT)),
        '0'
    );
END;
$sku$;

ALTER TABLE public."Product"
    ALTER COLUMN "sku"
    SET DEFAULT public.next_product_sku();

ALTER TABLE public."Product"
    ALTER COLUMN "sku" SET NOT NULL;

ALTER TABLE public."Product"
    ADD CONSTRAINT "Product_sku_key" UNIQUE ("sku");


-- Enforce SKU permanence even if a future code path attempts to update it.
CREATE OR REPLACE FUNCTION public.prevent_product_sku_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $sku$
BEGIN
    IF NEW."sku" IS DISTINCT FROM OLD."sku" THEN
        RAISE EXCEPTION 'Product SKU is permanent and cannot be changed';
    END IF;
    RETURN NEW;
END;
$sku$;

CREATE TRIGGER "Product_sku_immutable"
BEFORE UPDATE OF "sku" ON public."Product"
FOR EACH ROW
EXECUTE FUNCTION public.prevent_product_sku_change();

COMMIT;
