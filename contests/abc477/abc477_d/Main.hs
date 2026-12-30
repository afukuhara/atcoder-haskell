{-# LANGUAGE BangPatterns #-}
{-# OPTIONS_GHC -O2 -Wno-unused-imports -Wno-unused-matches -Wno-unused-top-binds #-}

import Control.Monad (replicateM)
import qualified Data.ByteString.Char8 as BS
import Data.Attoparsec.ByteString.Char8 hiding (take)
import qualified Data.Map.Strict as M
import Data.Maybe (fromJust)
import Data.Char (toLower, digitToInt)
import Data.List (sort, group, groupBy, sortBy, intercalate, scanl')
import Data.Bool
import Data.Array.IO (IOArray, IOUArray, newListArray, readArray, writeArray, newArray, getElems)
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

data Input = Input Int Int [Query]
  deriving (Show)

data Cell
  = Covered Char
  | Open Char Int
  deriving (Show)

getColor :: Cell -> Char
getColor (Covered c) = c
getColor (Open c _)  = c

data Query
  = Cover Int
  | Paint Char
  deriving (Show)

input :: Parser Input
input = do
  n <- int
  q <- int
  queries <- replicateM q $ do
    t <- int
    case t of
      1 -> Cover <$> int
      2 -> Paint . BS.head <$> word
      _ -> fail "Invalid query type"
  pure $ Input n q queries


solve :: Input -> IO ()
solve (Input n q queries) = do
  cells <- newArray (1, n) (Open 'a' 0) :: IO (IOArray Int Cell)
  loop 0 0 'a' cells queries

loop :: Int              -- 現在時刻
     -> Int              -- 最後の全体塗り替え時刻
     -> Char             -- 最後の全体塗り替え色
     -> IOArray Int Cell -- 各マスの状態
     -> [Query]
     -> IO ()
loop now lastPaintTime lastPaintColor cells (Cover j : restQueries) = do
  cell <- readArray cells j
  case cell of
    Open c t -> do
      let nc = if lastPaintTime >= t then lastPaintColor else c
      writeArray cells j (Covered nc)
      loop (now + 1) lastPaintTime lastPaintColor cells restQueries
    Covered c -> do
      writeArray cells j (Open c now)
      loop (now + 1) lastPaintTime lastPaintColor cells restQueries
loop now lastPaintTime lastPaintColor cells (Paint c : restQueries) = do
  loop (now + 1) now c cells restQueries
loop now lastPaintTime lastPaintColor cells [] = do
  putStrLn . map getColor' =<< getElems cells
  where
    getColor' (Covered c) = c
    getColor' (Open c t)
      | lastPaintTime > t = lastPaintColor
      | otherwise    = c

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