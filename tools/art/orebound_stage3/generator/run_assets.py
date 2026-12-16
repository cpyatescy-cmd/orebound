import sys
from runner import process
from specs import SP
for a in sys.argv[1:]: process(SP[a])
