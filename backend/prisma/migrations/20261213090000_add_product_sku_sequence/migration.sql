BEGIN;

-- Prevent concurrent product writes while the existing rows are assigned SKUs.
LOCK TABLE public."Product" IN ACCESS EXCLUSIVE MODE;

CREATE SEQUENCE public."Product_sku_seq"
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
SET "sku" = 'SKU-SKS-' || LPAD(numbered_products.sequence_number::TEXT, 3, '0')
FROM numbered_products
WHERE product."id" = numbered_products."id";

-- The next generated value is one greater than the number assigned above.
SELECT setval(
    'public."Product_sku_seq"'::regclass,
    GREATEST(COUNT(*), 1),
    COUNT(*) > 0
)
FROM public."Product";

ALTER TABLE public."Product"
    ALTER COLUMN "sku"
    SET DEFAULT (
        'SKU-SKS-' || LPAD(nextval('public."Product_sku_seq"'::regclass)::TEXT, 3, '0')
    );

ALTER TABLE public."Product"
    ALTER COLUMN "sku" SET NOT NULL;

ALTER TABLE public."Product"
    ADD CONSTRAINT "Product_sku_key" UNIQUE ("sku");

COMMIT;
