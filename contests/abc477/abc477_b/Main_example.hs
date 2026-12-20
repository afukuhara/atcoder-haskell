{-# LANGUAGE BangPatterns #-}
{-# OPTIONS_GHC -O2 -Wno-unused-imports -Wno-unused-matches -Wno-unused-top-binds #-}

import Control.Monad (replicateM)
import qualified Data.ByteString.Char8 as BS
import Data.Attoparsec.ByteString.Char8 hiding (take)
import qualified Data.Map.Strict as M
import Data.Char (toLower)
import Data.List (sort, group, groupBy, sortBy, intercalate, scanl')
import Data.Bool
import Data.Array.IO (IOUArray, newListArray, readArray, writeArray)
import Data.Array.Unboxed (UArray, listArray, (!))

-- Common parsers -------------------------------------------------------------

int :: Parser Int
int = skipSpace *> signed decimal

integer :: Parser Integer
integer = skipSpace *> signed decimal

word :: Parser BS.ByteString
word = skipSpace *> takeWhile1 (notInClass " \t\r\n")

ints :: Int -> Parser [Int]
ints = flip replicateM int

index :: Parser Int
index = subtract 1 <$> int

indices :: Int -> Parser [Int]
indices = flip replicateM index

pair :: Parser a -> Parser b -> Parser (a, b)
pair p q = (,) <$> p <*> q

-- Edit here ------------------------------------------------------------------

data Input = Input Int Int [Int]
  deriving (Show)

input :: Parser Input
input = do
  n  <- int
  d  <- int
  xs <- ints n
  pure $ Input n d xs

-- 全探索するアプローチ
solve_1 :: Input -> IO ()
solve_1 (Input n d xs) = do
  let people = zip [1..n] xs
      ans =
        [ i
        | (i, x) <- people
        , and [abs (x - y) >= d | (j, y) <- people, i /= j]
        ]

  print $ length ans
  putStrLn $ unwords $ map show ans

-- 元々のアルゴリズムを活かすアプローチ
solve_2 :: Input -> IO ()
solve_2 (Input n d xs) = do
  let people = sort $ zip xs [1..n]
      coords = map fst people
      left   = -10_000_000_000 : coords
      right  = drop 1 coords ++ [10_000_000_000]
      ans = sort
        [ i
        | (a, (b, i), c) <- zip3 left people right
        , b - a >= d
        , c - b >= d
        ]

  print $ length ans
  putStrLn $ unwords $ map show ans


-- Do not usually edit below ---------------------------------------------------

main :: IO ()
main = do
  bs <- BS.getContents
  case parseOnly (input <* skipSpace <* endOfInput) bs of
    Left err -> error err
    Right x  -> solve x


-- Library ---------------------------------------------------------------------

shakutori :: (a -> b -> Bool) -- 条件 p
         -> (b -> a -> b) -- 右端を伸ばす演算 op
         -> (b -> a -> b) -- 左端を縮める演算 invOp
         -> b -- 初期値 identity
         -> [a] -- 入力リスト as
         -> [Int] -- 条件を満たす部分列の長さのリスト
shakutori p op invOp identity as = go as as 0 identity
  where
    -- 右端が空になったら、左端を1つ縮める
    go (l:ls) [] len res = len : (go ls [] (len-1) (invOp res l))
    go lls@(l:ls) rrs@(r:rs) len res
      -- 条件 p を満たすなら、右端を1つ伸ばす
      | p r res = go lls rs (len + 1) (op res r)
      -- 長さが0であれば、スキップする
      | len == 0 = 0:(go ls rs 0 identity)
      -- 条件 p を満たさないなら、左端を1つ縮める
      | otherwise =  len : (go ls rrs (len-1) (invOp res l))
    go _ _ _ _ = []